import AVFoundation
import Speech
import SwiftUI

/// When to transcribe system audio, which is how the other side of a call is heard.
enum CallAudio: String, CaseIterable, Identifiable {
    case calls, always, off
    var id: String { rawValue }
    var title: String {
        switch self {
        case .calls: "During calls only"
        case .always: "Always"
        case .off: "Never"
        }
    }
}

/// User-adjustable settings, kept in UserDefaults.
enum Settings {
    /// Languages offered for transcription: one representative region for each language the engine supports.
    static let catalog: [(id: String, name: String)] = [
        ("en-US", "English"), ("ko-KR", "한국어"), ("ja-JP", "日本語"), ("zh-CN", "中文（简体）"), ("es-ES", "Español"),
        ("zh-TW", "中文（繁體）"), ("yue-CN", "粵語"), ("fr-FR", "Français"), ("de-DE", "Deutsch"), ("it-IT", "Italiano"), ("pt-BR", "Português"),
    ]

    /// How many languages can be on at once. The engine caps how many it keeps loaded.
    static var maxLanguages: Int { AssetInventory.maximumReservedLocales }

    static var languages: [String] {
        get {
            let stored = (UserDefaults.standard.stringArray(forKey: "languages") ?? []).filter { id in catalog.contains { $0.id == id } }
            return stored.isEmpty ? defaultLanguages : Array(stored.prefix(maxLanguages))
        }
        set { UserDefaults.standard.set(newValue, forKey: "languages") }
    }

    /// The languages this Mac is set to use, limited to those that can be transcribed. English if none match.
    static var defaultLanguages: [String] {
        var result: [String] = []
        for preferred in Locale.preferredLanguages {
            let language = Locale(identifier: preferred).language
            guard let code = language.languageCode?.identifier else { continue }
            let traditional = language.script?.identifier == "Hant"
            let match = catalog.first { entry in
                guard Locale(identifier: entry.id).language.languageCode?.identifier == code else { return false }
                return code != "zh" || (entry.id == "zh-TW") == traditional
            }
            if let match, !result.contains(match.id) { result.append(match.id) }
        }
        return result.isEmpty ? ["en-US"] : Array(result.prefix(maxLanguages))
    }

    static func name(of language: String) -> String {
        catalog.first { $0.id == language }?.name ?? language
    }

    /// The folder transcripts and recordings are saved in. Defaults to a Jeonsa folder on the Desktop.
    static var root: URL {
        get {
            UserDefaults.standard.string(forKey: "notesRoot").map { URL(fileURLWithPath: ($0 as NSString).expandingTildeInPath) }
                ?? FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Desktop/Jeonsa")
        }
        set { UserDefaults.standard.set(newValue.path, forKey: "notesRoot") }
    }

    static var callAudio: CallAudio {
        get { UserDefaults.standard.string(forKey: "callAudio").flatMap(CallAudio.init) ?? .calls }
        set { UserDefaults.standard.set(newValue.rawValue, forKey: "callAudio") }
    }

    static var showPill: Bool {
        get { UserDefaults.standard.object(forKey: "showPill") as? Bool ?? true }
        set { UserDefaults.standard.set(newValue, forKey: "showPill") }
    }

}

/// One line of the transcript, as shown in the transcript window.
struct TranscriptEntry: Identifiable, Equatable {
    let id = UUID()
    let date: Date
    let speaker: String
    let text: String
}

/// Appends lines to the day's transcript file. Safe to call from any thread.
final class TranscriptStore: @unchecked Sendable {
    let root: URL
    /// Where transcripts go when the chosen folder cannot be written, so nothing is lost.
    static let fallbackRoot = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Application Support/Jeonsa")
    private let lock = NSLock()
    private let day = DateFormatter()
    private let time = DateFormatter()

    init(root: URL) {
        self.root = root
        day.dateFormat = "yyyy-MM-dd"
        time.dateFormat = "HH:mm:ss"
    }

    func file(for date: Date, in root: URL? = nil) -> URL {
        (root ?? self.root).appendingPathComponent("transcripts/\(day.string(from: date)).md")
    }

    /// Appends one line and returns it. If the folder cannot be written, the line goes to the fallback
    /// location and `usedFallback` is true.
    func append(_ date: Date, speaker: String, text: String) -> (line: String, usedFallback: Bool) {
        lock.lock()
        defer { lock.unlock() }
        let line = "[\(time.string(from: date))] \(speaker): \(text)"
        do {
            try write(line, to: file(for: date))
            return (line, false)
        } catch {
            Log.write("Could not write to the save folder: \(error.localizedDescription)")
            try? write(line, to: file(for: date, in: Self.fallbackRoot))
            return (line, true)
        }
    }

    /// Reads back what has been written today, so the transcript window is not empty after a relaunch.
    func loadToday(limit: Int) -> [TranscriptEntry] {
        lock.lock()
        defer { lock.unlock() }
        let now = Date()
        guard let text = try? String(contentsOf: file(for: now), encoding: .utf8) else { return [] }
        let startOfDay = Calendar.current.startOfDay(for: now)
        let pattern = #/^\[(\d{2}):(\d{2}):(\d{2})\] ([^:]+): (.+)$/#
        return text.split(separator: "\n").suffix(limit).compactMap { line in
            guard let match = try? pattern.wholeMatch(in: line),
                  let hours = Double(match.1), let minutes = Double(match.2), let seconds = Double(match.3) else { return nil }
            return TranscriptEntry(date: startOfDay.addingTimeInterval(hours * 3600 + minutes * 60 + seconds),
                                   speaker: String(match.4), text: String(match.5))
        }
    }

    private func write(_ line: String, to url: URL) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        if !FileManager.default.fileExists(atPath: url.path) { FileManager.default.createFile(atPath: url.path, contents: nil) }
        let handle = try FileHandle(forWritingTo: url)
        defer { try? handle.close() }
        try handle.seekToEnd()
        try handle.write(contentsOf: Data((line + "\n").utf8))
    }
}

/// Switches read by the audio threads. Only the main thread changes them.
final class FeedSwitch: @unchecked Sendable {
    var mic = true
    var system = false
}

/// Input levels. Kept apart from `AppModel` so that five updates a second redraw only the level meters.
@MainActor
final class Meters: ObservableObject {
    @Published var mic: Float = -120
    @Published var system: Float = -120
}

@MainActor
final class AppModel: ObservableObject {
    enum Phase { case idle, starting, recording, failed }
    enum Problem { case microphoneDenied, other }

    /// Jeonsa opens idle: nothing is recorded, and no permission is asked for, until the user presses start.
    @Published private(set) var phase = Phase.idle
    /// What went wrong, when `phase` is `.failed`.
    @Published private(set) var problem: Problem?
    /// A sentence explaining the current state: progress while starting, the cause when failed.
    @Published private(set) var detail = ""
    /// Something the user should know while recording continues, such as transcripts going to the fallback folder.
    @Published private(set) var notice: String?
    @Published private(set) var entries: [TranscriptEntry] = []
    @Published private(set) var paused = false
    /// True when Jeonsa paused itself because the screen locked or the Mac went to sleep.
    @Published private(set) var pausedBySystem = false
    @Published private(set) var speaking = false
    @Published private(set) var inCall = false
    @Published private(set) var languages = Settings.languages
    @Published private(set) var root = Settings.root
    @Published var callAudio = Settings.callAudio {
        didSet {
            guard callAudio != oldValue else { return }
            Settings.callAudio = callAudio
            restart()
        }
    }
    @Published var showPill = Settings.showPill {
        didSet { Settings.showPill = showPill }
    }

    /// How many transcript lines the window keeps. The files on disk hold everything.
    private static let shownEntries = 300
    let meters = Meters()
    private(set) var store = TranscriptStore(root: Settings.root)
    private let feed = FeedSwitch()
    private let mic = MicCapture()
    private let system = SystemCapture()
    private var me: Transcriber?
    private var them: Transcriber?
    private var timer: Timer?
    private var ticks = 0
    private var restarting: Task<Void, Never>?
    private let echoCancelAllowed = UserDefaults.standard.object(forKey: "micEchoCancel") as? Bool ?? true
    private let echoGuardDB = UserDefaults.standard.object(forKey: "echoGuardDB") as? Float ?? 12
    // Diagnostics gathered over each minute.
    private var cpuMark = Log.cpuSeconds()
    private var micOpenTicks = 0
    private var systemOpenTicks = 0
    private var micPeakDuringOther: Float = -120
    private var micPeakOtherwise: Float = -120

    init() {
        // Show what was already written today, so the transcript is there before recording starts.
        entries = store.loadToday(limit: Self.shownEntries)
    }

    // MARK: State shown in the interface

    /// Two or three words for the pill and the menu.
    var headline: String {
        switch phase {
        case .idle: "Ready"
        case .starting: "Starting…"
        case .failed: problem == .microphoneDenied ? "Microphone access needed" : "Needs attention"
        case .recording: paused ? "Paused" : "Recording"
        }
    }

    /// A full sentence for tooltips and the transcript window.
    var explanation: String {
        switch phase {
        case .idle: "Not recording. Press start when you are ready."
        case .starting, .failed: detail
        case .recording:
            if pausedBySystem { "Paused while the screen is locked or the Mac is asleep." }
            else if paused { "Paused. Nothing is being recorded." }
            else if capturingCall { "Transcribing you and the other side of your call." }
            else { "Transcribing what the microphone hears." }
        }
    }

    /// True while system audio is being transcribed.
    var capturingCall: Bool {
        phase == .recording && !paused && them != nil && (callAudio == .always || inCall)
    }

    var languageSummary: String {
        languages.map(Settings.name(of:)).joined(separator: ", ")
    }

    // MARK: Lifecycle

    /// Starts recording. Called when the user presses start.
    func begin() {
        guard phase == .idle else { return }
        Task { await start() }
    }

    func retry() {
        restart()
    }

    private func start() async {
        phase = .starting
        problem = nil
        notice = nil
        detail = "Starting…"
        Log.write("Starting: languages \(languages.joined(separator: ",")), call audio \(callAudio.rawValue), folder \(root.path)")
        guard await AVCaptureDevice.requestAccess(for: .audio) else {
            Log.write("Microphone access denied")
            fail("Jeonsa needs microphone access to transcribe what you say. Allow it in System Settings, then reopen Jeonsa.", .microphoneDenied)
            return
        }
        do {
            detail = "Preparing speech models. A language is downloaded the first time it is used."
            me = try await makeTranscriber(speaker: "Me")
            them = callAudio == .off ? nil : try await makeTranscriber(speaker: "Them")
            if !paused { try startCaptures() }
            // Create the folder now. If it needs permission (the Desktop does), macOS asks here rather than mid-sentence.
            do {
                try FileManager.default.createDirectory(at: root.appendingPathComponent("transcripts"), withIntermediateDirectories: true)
            } catch {
                Log.write("Could not prepare the save folder: \(error.localizedDescription)")
                notice = fallbackNotice
            }
            phase = .recording
            timer = Timer.scheduledTimer(withTimeInterval: 0.2, repeats: true) { [weak self] _ in
                MainActor.assumeIsolated { self?.tick() }
            }
        } catch {
            Log.write("Could not start: \(error.localizedDescription)")
            fail(error.localizedDescription, .other)
        }
    }

    /// Rebuilds the transcription path after a setting changes. Changes made in quick succession are applied in order.
    private func restart() {
        guard phase != .idle else { return }
        let previous = restarting
        restarting = Task {
            await previous?.value
            timer?.invalidate()
            timer = nil
            stopCaptures()
            let old = [me, them]
            me = nil
            them = nil
            for transcriber in old { await transcriber?.finish() }   // speech already heard is saved under the old settings
            store = TranscriptStore(root: root)
            speaking = false
            await start()
        }
    }

    private func fail(_ message: String, _ problem: Problem) {
        timer?.invalidate()
        timer = nil
        stopCaptures()
        detail = message
        self.problem = problem
        phase = .failed
    }

    // MARK: Pausing

    func togglePause() {
        setPaused(!paused, bySystem: false)
    }

    /// The screen locked or the Mac is going to sleep: stop listening so that people nearby are not recorded
    /// while the user is away.
    func systemWentAway() {
        if phase != .idle, !paused { setPaused(true, bySystem: true) }
    }

    func systemCameBack() {
        if pausedBySystem { setPaused(false, bySystem: false) }
    }

    private func setPaused(_ value: Bool, bySystem: Bool) {
        guard value != paused else { return }
        paused = value
        pausedBySystem = value && bySystem
        speaking = false
        Log.write(value ? (bySystem ? "Paused by lock or sleep" : "Paused") : "Resumed")
        guard phase == .recording else { return }
        if value {
            stopCaptures()
        } else {
            do {
                try startCaptures()
            } catch {
                fail(error.localizedDescription, .other)
            }
        }
    }

    // MARK: Settings

    func setLanguage(_ id: String, enabled: Bool) {
        var next = languages.filter { $0 != id }
        if enabled { next.append(id) }
        guard !next.isEmpty, next.count <= Settings.maxLanguages, next != languages else { return }
        languages = next
        Settings.languages = next
        restart()
    }

    func setRoot(_ url: URL) {
        guard url != root else { return }
        root = url
        Settings.root = url
        store = TranscriptStore(root: url)
        restart()
    }

    // MARK: Capture

    private var fallbackNotice: String {
        "The save folder cannot be written. Transcripts are going to \(TranscriptStore.fallbackRoot.path) instead."
    }

    private func makeTranscriber(speaker: String) async throws -> Transcriber {
        let store = store
        let threshold = UserDefaults.standard.object(forKey: "speechThresholdDB") as? Float ?? -50
        return try await Transcriber.start(languages: languages, thresholdDB: threshold, onUtterance: { [weak self] utterance in
            // Write to disk first; the interface catches up afterwards.
            let saved = store.append(utterance.date, speaker: speaker, text: utterance.text)
            Task { @MainActor in
                guard let self else { return }
                self.entries.append(TranscriptEntry(date: utterance.date, speaker: speaker, text: utterance.text))
                if self.entries.count > Self.shownEntries { self.entries.removeFirst(self.entries.count - Self.shownEntries) }
                if saved.usedFallback { self.notice = self.fallbackNotice }
            }
        }, onError: { [weak self] error in
            Log.write("Transcription error (\(speaker)): \(error.localizedDescription)")
            Task { @MainActor in self?.fail("Transcription stopped: \(error.localizedDescription)", .other) }
        })
    }

    private func startCaptures() throws {
        guard let me else { return }
        let feed = feed
        applySwitches()
        try mic.start { buffer in if feed.mic { me.feed(buffer) } }
        guard let them else { return }
        do {
            try system.start { buffer in if feed.system { them.feed(buffer) } }
            Log.write("Capturing the microphone and system audio")
        } catch {
            Log.write("System audio capture failed: \(error.localizedDescription)")
            notice = "Call audio is unavailable, so only the microphone is transcribed. \(error.localizedDescription)"
        }
    }

    /// Stops both inputs and releases the microphone, so the system's recording indicator turns off.
    private func stopCaptures() {
        mic.stop()
        system.stop()
        me?.flush()
        them?.flush()
        meters.mic = -120
        meters.system = -120
    }

    private func tick() {
        guard !paused else { return }
        ticks += 1
        if ticks % 10 == 0 {   // every 2 s
            let now = CoreAudioObject.otherProcessUsingMic()
            if now != inCall {
                inCall = now
                Log.write(now ? "A call appears to have started" : "The call appears to have ended")
                if !now { them?.flush() }
            }
        }
        applySwitches()
        meters.mic = me?.levelDB ?? -120
        meters.system = them?.levelDB ?? -120
        let micOpen = me?.isOpen == true
        let systemOpen = them?.isOpen == true
        if speaking != (micOpen || systemOpen) { speaking = micOpen || systemOpen }

        if micOpen { micOpenTicks += 1 }
        if systemOpen { systemOpenTicks += 1 }
        let peak = me?.takePeakDB() ?? -120
        if systemOpen { micPeakDuringOther = max(micPeakDuringOther, peak) } else { micPeakOtherwise = max(micPeakOtherwise, peak) }
        if ticks % 300 == 0 {   // once a minute, record CPU use and levels
            let cpu = Log.cpuSeconds()
            Log.write(String(format: "Last minute: CPU %.1f%%, mic speech %d%%, system speech %d%%, mic peak %d dB (%d dB while the other side played)",
                             (cpu - cpuMark) / 60 * 100, micOpenTicks / 3, systemOpenTicks / 3, Int(micPeakOtherwise), Int(micPeakDuringOther)))
            cpuMark = cpu
            micOpenTicks = 0
            systemOpenTicks = 0
            micPeakDuringOther = -120
            micPeakOtherwise = -120
        }
    }

    private func applySwitches() {
        feed.mic = !paused
        feed.system = !paused && them != nil && (callAudio == .always || inCall)
        // Echo cancellation runs only while system audio is captured, and the microphone's threshold rises
        // while the other side is actually audible.
        // ponytail: residue was measured up to -41 dB, hence 12 dB. Lower `echoGuardDB` if short replies go missing.
        mic.echoCancel = feed.system && echoCancelAllowed
        me?.thresholdBoostDB = them?.isOpen == true ? echoGuardDB : 0
    }
}
