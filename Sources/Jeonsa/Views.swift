import ServiceManagement
import Sparkle
import SwiftUI

/// The translucent pill that floats on screen: shows whether Jeonsa is listening and starts or stops it.
struct PillView: View {
    @ObservedObject var model: AppModel
    let showTranscript: () -> Void
    let showSettings: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(spacing: 8) {
            indicator
                .frame(width: 18, height: 18)
                .accessibilityHidden(true)
            Text(model.headline)
                .font(.system(size: 13, weight: .medium))
                .fixedSize()
            if model.capturingCall {
                Image(systemName: "phone.fill")
                    .font(.system(size: 10))
                    .foregroundStyle(.secondary)
                    .help("The other side of your call is being transcribed")
                    .accessibilityLabel("Call audio is being transcribed")
            }
            controls
        }
        .padding(.leading, 14)
        .padding(.trailing, 10)
        .padding(.vertical, 7)
        .frame(minHeight: 42)
        .glassEffect(.regular, in: Capsule())
        .help(model.explanation)
        .contextMenu {
            Button("Show Transcript", action: showTranscript)
            Button("Settings…", action: showSettings)
            Divider()
            Button("Hide This Pill") { model.showPill = false }
            Button("Quit Jeonsa") {
                // Finish the SwiftUI action before AppKit waits for pending transcript writes.
                NSApp.perform(#selector(NSApplication.terminate(_:)), with: nil, afterDelay: 0)
            }
        }
        .padding(10)   // room for the glass shadow
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Jeonsa, \(model.headline)")
    }

    /// State is carried by shape as well as colour, so it reads without colour vision.
    @ViewBuilder private var indicator: some View {
        switch model.phase {
        case .idle:
            Circle().strokeBorder(.secondary, lineWidth: 1.5).frame(width: 10, height: 10)
        case .starting, .stopping:
            ProgressView().controlSize(.small)
        case .failed:
            Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.orange)
        case .recording:
            if model.paused {
                Image(systemName: "pause.fill").font(.system(size: 10)).foregroundStyle(.secondary)
            } else {
                Circle()
                    .fill(.red)
                    .frame(width: 10, height: 10)
                    .scaleEffect(model.speaking && !reduceMotion ? 1.5 : 1)
                    .opacity(model.speaking || !reduceMotion ? 1 : 0.7)
                    .animation(.easeInOut(duration: 0.25), value: model.speaking)
            }
        }
    }

    @ViewBuilder private var controls: some View {
        switch model.phase {
        case .idle:
            iconButton("play.fill", "Start recording") { model.begin() }
            iconButton("text.alignleft", "Show transcript", action: showTranscript)
        case .starting, .stopping:
            EmptyView()
        case .failed:
            iconButton("arrow.right.circle.fill", "Show what is wrong", action: showTranscript)
        case .recording:
            iconButton("stop.fill", "Stop recording") { model.stop() }
            iconButton("text.alignleft", "Show transcript", action: showTranscript)
        }
    }

    private func iconButton(_ symbol: String, _ name: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 13, weight: .semibold))
                .frame(width: 28, height: 28)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .help(name)
        .accessibilityLabel(name)
    }
}

/// The live transcript, with the state of each input and anything that needs the user's attention.
struct TranscriptView: View {
    @ObservedObject var model: AppModel

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            Divider()
            transcript
            Divider()
            footer
        }
        .frame(minWidth: 480, idealWidth: 600, minHeight: 360, idealHeight: 560)
    }

    private var header: some View {
        let file = model.transcriptFile
        return VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text(model.headline).font(.headline)
                Spacer()
                Button {
                    NSWorkspace.shared.activateFileViewerSelecting([file])
                } label: {
                    Label(file.lastPathComponent, systemImage: "doc.text")
                }
                .buttonStyle(.link)
                .font(.caption)
                .disabled(!FileManager.default.fileExists(atPath: file.path))
                .help(displayPath(file))
            }
            if model.phase == .failed {
                banner("exclamationmark.triangle.fill", .orange, model.explanation) {
                    if model.problem == .microphoneDenied { Button("Open System Settings") { openMicrophoneSettings() } }
                    Button("Try Again") { model.retry() }
                }
            } else {
                Text(model.explanation).foregroundStyle(.secondary).lineLimit(2)
            }
            if let notice = model.notice {
                banner("info.circle.fill", .secondary, notice) {}
            }
            LevelsView(meters: model.meters, callStatus: callStatus)
        }
        .padding(14)
    }

    private var callStatus: String? {
        switch model.callAudio {
        case .off: "Off"
        case .calls where model.phase == .recording: model.inCall ? "On a call" : "Waiting for a call"
        default: nil
        }
    }

    private func banner(_ symbol: String, _ color: Color, _ text: String, @ViewBuilder actions: () -> some View) -> some View {
        HStack(spacing: 10) {
            Image(systemName: symbol).foregroundStyle(color).accessibilityHidden(true)
            Text(text).fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 8)
            actions()
        }
        .padding(10)
        .background(.quaternary.opacity(0.5), in: RoundedRectangle(cornerRadius: 8))
    }

    @ViewBuilder private var transcript: some View {
        if model.entries.isEmpty {
            ContentUnavailableView("No transcript yet", systemImage: "waveform",
                                   description: Text(model.phase == .idle ? "Press Start Recording and what you say will appear here."
                                                     : "What you say appears here a moment after you say it."))
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            ScrollView {
                LazyVStack(spacing: 14) {
                    ForEach(Turn.group(model.entries)) { TurnView(turn: $0) }
                }
                .padding(16)
            }
            .defaultScrollAnchor(.bottom)   // stays at the newest line as the transcript grows
        }
    }

    private var footer: some View {
        HStack {
            if model.phase == .idle {
                Button("Start Recording") { model.begin() }.buttonStyle(.borderedProminent)
            } else if model.phase == .recording {
                Button("Stop Recording") { model.stop() }
            } else if model.phase == .failed {
                Button("End Session") { model.stop() }
            }
            Button("Show in Finder") { NSWorkspace.shared.open(model.transcriptFile.deletingLastPathComponent()) }
            Spacer()
            Text(model.languageSummary).font(.caption).foregroundStyle(.secondary).lineLimit(1)
        }
        .padding(12)
    }
}

/// How each speaker is drawn. A speaker is told apart by side and by name as well as by colour.
enum SpeakerStyle {
    /// Labels that mean the user's own microphone, including the one earlier versions wrote.
    private static let mine: Set<String> = ["Me", "나"]
    private static let others: [Color] = [.orange, .green, .purple, .pink, .teal, .indigo, .brown]

    static func isMine(_ speaker: String) -> Bool { mine.contains(speaker) }

    /// Blue for the user. Everyone else gets a colour that depends only on their name, so the same speaker
    /// keeps the same colour from day to day.
    static func color(for speaker: String) -> Color {
        if isMine(speaker) { return .blue }
        if speaker == "Them" || speaker == "상대" { return others[0] }
        let seed = speaker.unicodeScalars.reduce(0) { ($0 &* 31 &+ Int($1.value)) % 9973 }
        return others[1 + seed % (others.count - 1)]
    }
}

/// Consecutive lines by one speaker, shown together under a single name and time.
struct Turn: Identifiable {
    let id: UUID
    let speaker: String
    let start: Date
    var entries: [TranscriptEntry]

    /// A new turn starts when the speaker changes or after a minute of nobody adding to it.
    static func group(_ entries: [TranscriptEntry]) -> [Turn] {
        var turns: [Turn] = []
        for entry in entries {
            if let last = turns.last, last.speaker == entry.speaker,
               let previous = last.entries.last, entry.date.timeIntervalSince(previous.date) < 60 {
                turns[turns.count - 1].entries.append(entry)
            } else {
                turns.append(Turn(id: entry.id, speaker: entry.speaker, start: entry.date, entries: [entry]))
            }
        }
        return turns
    }
}

struct TurnView: View {
    let turn: Turn

    private static let clock: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm"
        return formatter
    }()

    var body: some View {
        let mine = SpeakerStyle.isMine(turn.speaker)
        let color = SpeakerStyle.color(for: turn.speaker)
        VStack(alignment: mine ? .trailing : .leading, spacing: 4) {
            HStack(spacing: 6) {
                Text(turn.speaker).font(.caption.weight(.semibold)).foregroundStyle(color)
                Text(Self.clock.string(from: turn.start)).font(.caption).foregroundStyle(.secondary).monospacedDigit()
            }
            ForEach(turn.entries) { entry in
                Text(entry.text)
                    .textSelection(.enabled)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background(color.opacity(0.16), in: RoundedRectangle(cornerRadius: 13))
                    .frame(maxWidth: 460, alignment: mine ? .trailing : .leading)
            }
        }
        .frame(maxWidth: .infinity, alignment: mine ? .trailing : .leading)
        .accessibilityElement(children: .combine)
    }
}

/// Input level meters. Observes `Meters` alone, so frequent updates do not redraw the rest of the window.
struct LevelsView: View {
    @ObservedObject var meters: Meters
    let callStatus: String?

    var body: some View {
        HStack(spacing: 18) {
            meter("Microphone", meters.mic)
            meter("System audio", meters.system)
            if let callStatus { Text(callStatus).font(.caption).foregroundStyle(.secondary) }
        }
    }

    private func meter(_ name: String, _ db: Float) -> some View {
        HStack(spacing: 6) {
            Text(name).font(.caption)
            ProgressView(value: Double(max(0, min(1, (db + 70) / 70)))).frame(width: 90)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(name)
        .accessibilityValue(db <= -119 ? "No signal" : "\(Int(db)) decibels")
    }
}

/// Transcription languages, call audio, where files are saved, and whether the pill is shown.
struct SettingsView: View {
    @ObservedObject var model: AppModel
    let updater: SPUUpdater
    @State private var opensAtLogin = SMAppService.mainApp.status == .enabled
    @State private var updatesAutomatically: Bool?
    @State private var loginItemError: String?

    var body: some View {
        Form {
            Section {
                Toggle("Record automatically", isOn: Binding(get: { model.autoStart }, set: setRecordsAutomatically))
                Toggle("Open Jeonsa when you log in", isOn: Binding(get: { opensAtLogin }, set: setOpensAtLogin))
                Toggle("Show the floating pill", isOn: $model.showPill)
                Toggle("Update automatically", isOn: Binding(get: { updatesAutomatically ?? updater.automaticallyDownloadsUpdates }, set: setUpdatesAutomatically))
            } header: {
                Text("General")
            } footer: {
                Text(loginItemError ?? "Recording automatically, Jeonsa opens when you log in and starts recording when it opens or the lid opens. Closing the lid ends the recording. Turned off, Jeonsa waits for you to press start. It stays available from the menu bar when the pill is hidden. New versions from GitHub are installed when Jeonsa quits, never during a recording.")
            }
            Section {
                ForEach(Settings.catalog, id: \.id) { language in
                    let isOn = model.languages.contains(language.id)
                    Toggle(language.name, isOn: Binding(get: { isOn }, set: { model.setLanguage(language.id, enabled: $0) }))
                        // The last language cannot be turned off, and no more can be turned on at the limit.
                        .disabled(isOn ? model.languages.count == 1 : model.languages.count >= Settings.maxLanguages)
                }
            } header: {
                Text("Languages")
            } footer: {
                Text("With several languages on, each thing said is written in the language that fits it best. Keep on only the languages you actually speak: fewer is more accurate. Up to \(Settings.maxLanguages) at once. Mixing languages inside one sentence is not handled well.")
            }
            Section {
                Picker("Transcribe call audio", selection: $model.callAudio) {
                    ForEach(CallAudio.allCases) { Text($0.title).tag($0) }
                }
            } header: {
                Text("Calls")
            } footer: {
                Text("Call audio is everything other apps play. “During calls only” listens while another app is using the microphone, so music and videos stay out of the transcript.")
            }
            Section("Files") {
                LabeledContent("Save to") {
                    Text(displayPath(model.root)).lineLimit(1).truncationMode(.head).textSelection(.enabled)
                }
                HStack {
                    Button("Change…") { chooseFolder(for: model) }
                    Button("Show in Finder") { NSWorkspace.shared.open(model.root) }
                }
                Toggle("Save audio recordings", isOn: $model.saveAudio)
                Text("Audio goes to recordings/ beside the transcripts, about 22 MB an hour. Days older than \(Settings.keepAudioDays) are deleted; move a file elsewhere to keep it.")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
        .frame(width: 460, height: 720)
    }

    private func setUpdatesAutomatically(_ enabled: Bool) {
        updater.automaticallyChecksForUpdates = enabled
        updater.automaticallyDownloadsUpdates = enabled
        updatesAutomatically = enabled
    }

    /// Turning automatic recording on also opens Jeonsa at login, so the Mac records from the moment it is opened.
    /// Turning it off leaves the login item alone; the switch below controls it.
    private func setRecordsAutomatically(_ enabled: Bool) {
        model.autoStart = enabled
        if enabled, !opensAtLogin { setOpensAtLogin(true) }
    }

    private func setOpensAtLogin(_ enabled: Bool) {
        do {
            if enabled { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
            loginItemError = nil
        } catch {
            loginItemError = "Could not change the login item: \(error.localizedDescription)"
        }
        opensAtLogin = SMAppService.mainApp.status == .enabled
    }
}

/// A path with the home folder shortened to "~".
func displayPath(_ url: URL) -> String {
    (url.path as NSString).abbreviatingWithTildeInPath
}

@MainActor
func chooseFolder(for model: AppModel) {
    let panel = NSOpenPanel()
    panel.canChooseDirectories = true
    panel.canChooseFiles = false
    panel.canCreateDirectories = true
    panel.directoryURL = model.root
    panel.prompt = "Choose"
    panel.message = "Choose where Jeonsa saves transcripts."
    if panel.runModal() == .OK, let url = panel.url { model.setRoot(url) }
}

@MainActor
func openMicrophoneSettings() {
    if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Microphone") {
        NSWorkspace.shared.open(url)
    }
}
