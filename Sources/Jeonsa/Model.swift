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

    /// Start recording when Jeonsa opens and whenever the lid opens. On by default.
    static var autoStart: Bool {
        get { UserDefaults.standard.object(forKey: "autoStart") as? Bool ?? true }
        set { UserDefaults.standard.set(newValue, forKey: "autoStart") }
    }

    static var showPill: Bool {
        get { UserDefaults.standard.object(forKey: "showPill") as? Bool ?? true }
        set { UserDefaults.standard.set(newValue, forKey: "showPill") }
    }

    /// Keep the audio next to the transcript, so a session can be transcribed again later. On by default.
    static var saveAudio: Bool {
        get { UserDefaults.standard.object(forKey: "saveAudio") as? Bool ?? true }
        set { UserDefaults.standard.set(newValue, forKey: "saveAudio") }
    }

    /// Days of audio to keep; older days are deleted at the start of a session. 0 keeps everything.
    static var keepAudioDays: Int {
        UserDefaults.standard.object(forKey: "keepAudioDays") as? Int ?? 14
    }
}

/// Saves what one input hears to .m4a files under `recordings/YYYY-MM-DD/`. A file opens at the first sound
/// after capture starts and is named by that wall-clock time, so transcript times line up with it. A pause
/// or a change in the input's format starts a new file. Safe to call from any thread.
final class AudioRecorder: @unchecked Sendable {
    private let root: URL
    private let label: String
    private let lock = NSLock()
    private var file: AVAudioFile?
    private var format: AVAudioFormat?
    private var broken = false
    private static let day: DateFormatter = { let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd"; return f }()
    private static let time: DateFormatter = { let f = DateFormatter(); f.dateFormat = "HH-mm-ss"; return f }()

    init(root: URL, label: String) {
        self.root = root
        self.label = label
    }

    func write(_ buffer: AVAudioPCMBuffer) {
        lock.lock()
        defer { lock.unlock() }
        if let format, !Self.same(format, buffer.format) { closeFile() }
        if file == nil, !broken { file = open(for: buffer.format) }
        guard let file else { return }
        do {
            try file.write(from: buffer)
        } catch {
            Log.write("Could not save \(label) audio: \(error.localizedDescription)")
            closeFile()
            broken = true   // Until the next capture start, so a failing disk does not flood the log.
        }
    }

    func close() {
        lock.lock()
        closeFile()
        broken = false
        lock.unlock()
    }

    private func closeFile() {
        file?.close()
        file = nil
        format = nil
    }

    private func open(for source: AVAudioFormat) -> AVAudioFile? {
        let now = Date()
        let name = "recordings/\(Self.day.string(from: now))/\(Self.time.string(from: now))-\(label).m4a"
        let settings: [String: Any] = [
            AVFormatIDKey: kAudioFormatMPEG4AAC,
            AVSampleRateKey: source.sampleRate,
            AVNumberOfChannelsKey: source.channelCount,
            AVEncoderBitRateKey: 48_000 * Int(source.channelCount),   // About 22 MB an hour for the microphone.
        ]
        for base in [root, TranscriptStore.fallbackRoot] {
            var url = base.appendingPathComponent(name)
            // A new file within the same second (a quick pause and resume) must not overwrite the last one.
            var n = 1
            while FileManager.default.fileExists(atPath: url.path) {
                n += 1
                url = base.appendingPathComponent(name.replacingOccurrences(of: ".m4a", with: "-\(n).m4a"))
            }
            do {
                try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
                let opened = try AVAudioFile(forWriting: url, settings: settings, commonFormat: source.commonFormat,
                                             interleaved: source.isInterleaved)
                format = source
                return opened
            } catch {
                Log.write("Could not create \(url.path): \(error.localizedDescription)")
            }
        }
        broken = true
        return nil
    }

    private static func same(_ a: AVAudioFormat, _ b: AVAudioFormat) -> Bool {
        a.sampleRate == b.sampleRate && a.channelCount == b.channelCount
            && a.commonFormat == b.commonFormat && a.isInterleaved == b.isInterleaved
    }

    /// Deletes day folders in `recordings/` older than `days` days. Leaves anything else in the folder alone.
    static func deleteOld(in root: URL, keepingDays days: Int) {
        guard days > 0, let cutoff = Calendar.current.date(byAdding: .day, value: -days, to: Calendar.current.startOfDay(for: Date())) else { return }
        let folder = root.appendingPathComponent("recordings")
        for name in (try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? [] {
            guard let date = day.date(from: name), date < cutoff else { continue }
            do {
                try FileManager.default.removeItem(at: folder.appendingPathComponent(name))
                Log.write("Deleted audio from \(name)")
            } catch {
                Log.write("Could not delete audio from \(name): \(error.localizedDescription)")
            }
        }
    }
}

/// One line of the transcript, as shown in the transcript window.
struct TranscriptEntry: Identifiable, Equatable {
    let id = UUID()
    let date: Date
    let speaker: String
    let text: String
    var needsCopy = false
}

/// Appends lines to the day's transcript file. Safe to call from any thread.
final class TranscriptStore: @unchecked Sendable {
    let root: URL
    /// Where to try saving if the chosen folder cannot be written.
    static let fallbackRoot = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Application Support/Jeonsa")
    private let lock = NSLock()
    private let day = DateFormatter()
    private let time = DateFormatter()
    private let minute = DateFormatter()
    private var headingPending = false

    init(root: URL) {
        self.root = root
        day.dateFormat = "yyyy-MM-dd"
        time.dateFormat = "HH:mm:ss"
        minute.dateFormat = "HH:mm"
    }

    /// Marks the start of a recording session. The next line written is preceded by a heading with its time,
    /// so sessions can be told apart in the day's file. Nothing is written if the session stays silent.
    func beginSession() {
        lock.lock()
        headingPending = true
        lock.unlock()
    }

    func file(for date: Date, in root: URL? = nil) -> URL {
        (root ?? self.root).appendingPathComponent("transcripts/\(day.string(from: date)).md")
    }

    /// Returns the file that actually received the line, including when the fallback folder was used.
    func append(_ date: Date, speaker: String, text: String) throws -> URL {
        lock.lock()
        defer { lock.unlock() }
        var line = "[\(time.string(from: date))] \(speaker): \(text)"
        if headingPending {
            line = "\n## \(minute.string(from: date))\n\n" + line
        }
        var url = file(for: date)
        do {
            try write(line, to: url)
        } catch {
            Log.write("Could not write to the save folder: \(error.localizedDescription)")
            url = file(for: date, in: Self.fallbackRoot)
            try write(line, to: url)
        }
        headingPending = false
        return url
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
    enum Phase { case idle, starting, recording, stopping, failed }
    enum Problem { case microphoneDenied, other }

    /// Jeonsa opens idle: nothing is recorded, and no permission is asked for, until the user presses start.
    @Published private(set) var phase = Phase.idle {
        didSet { holdAwake() }
    }
    /// What went wrong, when `phase` is `.failed`.
    @Published private(set) var problem: Problem?
    /// A sentence explaining the current state: progress while starting, the cause when failed.
    @Published private(set) var detail = ""
    /// Something the user should know while recording continues, such as transcripts going to the fallback folder.
    @Published private(set) var notice: String?
    @Published private(set) var entries: [TranscriptEntry] = []
    @Published private var lastSavedFile: URL?
    /// True while Jeonsa has paused itself because the screen is locked.
    @Published private(set) var paused = false {
        didSet { holdAwake() }
    }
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
    @Published var autoStart = Settings.autoStart {
        didSet { Settings.autoStart = autoStart }
    }
    @Published var showPill = Settings.showPill {
        didSet { Settings.showPill = showPill }
    }
    @Published var saveAudio = Settings.saveAudio {
        didSet {
            guard saveAudio != oldValue else { return }
            Settings.saveAudio = saveAudio
            restart()
        }
    }

    /// How many transcript lines the window keeps. The files on disk hold everything.
    private static let shownEntries = 300
    let meters = Meters()
    private var store = TranscriptStore(root: Settings.root)
    private var sessionID = UUID()
    private let feed = FeedSwitch()
    private let mic = MicCapture()
    private let system = SystemCapture()
    private var me: Transcriber?
    private var them: Transcriber?
    private var recorders: [AudioRecorder] = []
    private var timer: Timer?
    private var ticks = 0
    private var lidOpenSeen = false
    private var restarting: Task<Void, Never>?
    private let echoCancelAllowed = UserDefaults.standard.object(forKey: "micEchoCancel") as? Bool ?? true
    private let echoGuardDB = UserDefaults.standard.object(forKey: "echoGuardDB") as? Float ?? 12
    // Diagnostics gathered over each minute.
    private var cpuMark = Log.cpuSeconds()
    private var micOpenTicks = 0
    private var systemOpenTicks = 0
    private var micPeakDuringOther: Float = -120
    private var micPeakOtherwise: Float = -120

    // MARK: State shown in the interface

    /// Two or three words for the pill and the menu.
    var headline: String {
        switch phase {
        case .idle: "Ready"
        case .starting: "Starting…"
        case .stopping: "Finishing…"
        case .failed: problem == .microphoneDenied ? "Microphone access needed" : "Needs attention"
        case .recording: paused ? "Paused" : "Recording"
        }
    }

    /// A full sentence for tooltips and the transcript window.
    var explanation: String {
        switch phase {
        case .idle: "Not recording. Press start when you are ready."
        case .starting, .failed: detail
        case .stopping: "Saving the last words of this session."
        case .recording:
            if paused { "Paused while the screen is locked." }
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

    var transcriptFile: URL { lastSavedFile ?? store.file(for: Date()) }

    /// The folder holding transcripts/ and recordings/, including the fallback folder when that is in use.
    var folder: URL { transcriptFile.deletingLastPathComponent().deletingLastPathComponent() }

    // MARK: Lifecycle

    /// Starts a new recording session. Called when the user presses start.
    /// The transcript window starts empty each time; everything from earlier sessions stays in the files.
    func begin() {
        guard phase == .idle else { return }
        phase = .starting
        sessionID = UUID()
        lidOpenSeen = false
        lastSavedFile = nil
        entries = []
        store.beginSession()
        restarting = Task { await start() }
    }

    /// Fills the transcript with a made-up conversation. Used with `--sample` to check the interface and to
    /// take screenshots without showing anyone's real words.
    func loadSample() {
        let script: [(String, String)] = [
            ("Me", "Thanks for joining. Let's settle the release plan today."),
            ("Me", "I think payments should come before the login rework."),
            ("Them", "Agreed. Payments is what customers are waiting for."),
            ("Them", "결제는 이번 주 안에 끝낼 수 있을 것 같아요."),
            ("Me", "좋아요. 그럼 로그인은 다음 주로 미룰게요."),
            ("Me", "One more thing: can design share the new screens by Wednesday?"),
            ("Speaker 2", "Yes, Wednesday works. I will send them in the morning."),
            ("Speaker 3", "Then we can test together on Friday."),
            ("Me", "Perfect. Friday it is."),
        ]
        let start = Calendar.current.date(bySettingHour: 14, minute: 10, second: 0, of: Date()) ?? Date()
        entries = (0..<45).map { index in
            let (speaker, text) = script[index % script.count]
            return TranscriptEntry(date: start.addingTimeInterval(Double(index) * 19), speaker: speaker, text: text)
        }
    }

    /// Ends the session and releases the microphone, so the system's recording indicator turns off.
    /// Clear the live conversation immediately. Final recognition results can still reach the file.
    @discardableResult
    func stop() -> Task<Void, Never>? {
        if phase == .stopping { return restarting }
        guard phase == .recording || phase == .failed else { return nil }
        phase = .stopping
        entries.removeAll { !$0.needsCopy }
        Log.write("Stopped")
        let previous = restarting
        restarting = Task {
            await previous?.value
            await finishTranscribers()
            paused = false
            speaking = false
            inCall = false
            problem = nil
            phase = .idle
        }
        return restarting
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
            AudioRecorder.deleteOld(in: root, keepingDays: Settings.keepAudioDays)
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
        guard phase != .idle, phase != .stopping else { return }
        let previous = restarting
        restarting = Task {
            await previous?.value
            guard phase != .stopping else { return }
            phase = .starting
            await finishTranscribers()
            speaking = false
            await start()
        }
    }

    private func finishTranscribers() async {
        timer?.invalidate()
        timer = nil
        stopCaptures()
        let old = [me, them]
        me = nil
        them = nil
        for transcriber in old { await transcriber?.finish() }
    }

    private func fail(_ message: String, _ problem: Problem) {
        timer?.invalidate()
        timer = nil
        stopCaptures()
        detail = message
        self.problem = problem
        phase = .failed
    }

    // MARK: Lock and sleep

    private var awake: NSObjectProtocol?
    var keepsMacAwake: Bool { awake != nil }

    /// While recording, the display and the Mac stay awake. Otherwise an idle screen locks itself after a few
    /// minutes and the pause below cuts a long lecture short. Locking the screen yourself still pauses.
    // ponytail: the display stays lit for the whole session; dim it instead if battery life becomes a complaint.
    private func holdAwake() {
        let wanted = (phase == .starting || phase == .recording) && !paused
        if wanted, awake == nil {
            awake = ProcessInfo.processInfo.beginActivity(options: [.userInitiated, .idleDisplaySleepDisabled],
                                                          reason: "Jeonsa is recording")
            Log.write("Keeping the Mac awake while recording")
        } else if !wanted, let awake {
            ProcessInfo.processInfo.endActivity(awake)
            self.awake = nil
            Log.write("Letting the Mac sleep")
        }
    }

    /// The screen locked: stop listening so that people nearby are not recorded while the user is away.
    func systemWentAway() {
        setPaused(true)
    }

    func systemCameBack() {
        setPaused(false)
    }

    private func setPaused(_ value: Bool) {
        guard phase == .starting || phase == .recording, value != paused else { return }
        paused = value
        speaking = false
        Log.write(value ? "Paused by lock or sleep" : "Resumed")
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
        lastSavedFile = nil
        if phase != .idle { store.beginSession() }
        restart()
    }

    // MARK: Capture

    private var fallbackNotice: String {
        "The save folder cannot be written. Transcripts are going to \(TranscriptStore.fallbackRoot.path) instead."
    }

    private func makeTranscriber(speaker: String) async throws -> Transcriber {
        let store = store
        let sessionID = sessionID
        let threshold = UserDefaults.standard.object(forKey: "speechThresholdDB") as? Float ?? -50
        return try await Transcriber.start(languages: languages, thresholdDB: threshold, onUtterance: { [weak self] utterance in
            // Write to disk first; the interface catches up afterwards.
            let saved = Result { try store.append(utterance.date, speaker: speaker, text: utterance.text) }
            Task { @MainActor in
                guard let self, self.sessionID == sessionID else { return }
                var entry = TranscriptEntry(date: utterance.date, speaker: speaker, text: utterance.text)
                switch saved {
                case .success(let url):
                    if self.store === store {
                        self.lastSavedFile = url
                        if url != store.file(for: utterance.date) { self.notice = self.fallbackNotice }
                    }
                    guard self.phase != .stopping, self.phase != .idle else { return }
                case .failure(let error):
                    entry.needsCopy = true
                    self.notice = "Could not save some words. Copy them from this window before starting a new session. \(error.localizedDescription)"
                }
                self.entries.append(entry)
                if self.entries.count > Self.shownEntries { self.entries.removeFirst(self.entries.count - Self.shownEntries) }
            }
        }, onError: { [weak self] error in
            Log.write("Transcription error (\(speaker)): \(error.localizedDescription)")
            Task { @MainActor in
                guard let self, self.sessionID == sessionID, self.phase == .recording else { return }
                self.fail("Transcription stopped: \(error.localizedDescription)", .other)
            }
        })
    }

    private func startCaptures() throws {
        guard let me else { return }
        let feed = feed
        applySwitches()
        // Audio is saved only while it is being transcribed, so call audio stays out of the files outside calls.
        let micAudio = saveAudio ? AudioRecorder(root: root, label: "me") : nil
        let systemAudio = saveAudio && them != nil ? AudioRecorder(root: root, label: "them") : nil
        recorders = [micAudio, systemAudio].compactMap { $0 }
        try mic.start { buffer in
            guard feed.mic else { return }
            me.feed(buffer)
            micAudio?.write(buffer)
        }
        guard let them else { return }
        do {
            try system.start { buffer in
                guard feed.system else { return }
                them.feed(buffer)
                systemAudio?.write(buffer)
            }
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
        for recorder in recorders { recorder.close() }
        recorders = []
        me?.flush()
        them?.flush()
        meters.mic = -120
        meters.system = -120
    }

    private func tick() {
        // Closing the lid ends the session. The Mac does not always sleep at once, so read the lid itself.
        // Only a close seen during the session counts, so recording with the lid already shut (an external
        // display) still works.
        if Lid.isClosed {
            if lidOpenSeen {
                Log.write("The lid closed; ending the session")
                stop()
                return
            }
        } else {
            lidOpenSeen = true
        }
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
