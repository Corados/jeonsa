import AVFoundation
import SwiftUI

/// The translucent pill that floats on screen: shows whether Jeonsa is listening and pauses or resumes it.
struct PillView: View {
    @ObservedObject var model: AppModel
    let showTranscript: () -> Void
    let showWelcome: () -> Void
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
            Button("Quit Jeonsa") { NSApp.terminate(nil) }
        }
        .padding(10)   // room for the glass shadow
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Jeonsa, \(model.headline)")
    }

    /// State is carried by shape as well as colour, so it reads without colour vision.
    @ViewBuilder private var indicator: some View {
        switch model.phase {
        case .setup:
            Circle().strokeBorder(.secondary, lineWidth: 1.5).frame(width: 10, height: 10)
        case .starting:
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
        case .setup:
            iconButton("arrow.right.circle.fill", "Set up Jeonsa", action: showWelcome)
        case .starting:
            EmptyView()
        case .failed:
            iconButton("arrow.right.circle.fill", "Show what is wrong", action: showTranscript)
        case .recording:
            iconButton(model.paused ? "play.fill" : "pause.fill", model.paused ? "Resume recording" : "Pause recording") { model.togglePause() }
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

/// Shown on first launch. Explains what Jeonsa does and what it will ask for; nothing records until Start.
struct WelcomeView: View {
    @ObservedObject var model: AppModel
    let showSettings: () -> Void
    let done: () -> Void
    @State private var microphone = AVCaptureDevice.authorizationStatus(for: .audio)

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 6) {
                Text("Welcome to Jeonsa").font(.title2.bold())
                Text("Jeonsa keeps a written record of what you say and of the other side of your calls. Speech is turned into text on this Mac and saved as plain files. Nothing is sent anywhere.")
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            VStack(spacing: 0) {
                row("mic.fill", "Microphone", "Needed to transcribe what you say.") {
                    switch microphone {
                    case .authorized:
                        Label("Allowed", systemImage: "checkmark.circle.fill").foregroundStyle(.green)
                    case .notDetermined:
                        Button("Allow…") {
                            Task {
                                _ = await AVCaptureDevice.requestAccess(for: .audio)
                                microphone = AVCaptureDevice.authorizationStatus(for: .audio)
                            }
                        }
                    default:
                        Button("Open System Settings") { openMicrophoneSettings() }
                    }
                }
                Divider()
                row("phone.fill", "Call audio", "Transcribes the other side of a call. macOS will ask to record system audio.") {
                    Picker("Call audio", selection: $model.callAudio) {
                        ForEach(CallAudio.allCases) { Text($0.title).tag($0) }
                    }
                    .labelsHidden()
                    .fixedSize()
                }
                Divider()
                row("globe", "Languages", model.languageSummary) {
                    Button("Change…", action: showSettings)
                }
                Divider()
                row("folder.fill", "Saved to", displayPath(model.root)) {
                    Button("Change…") { chooseFolder(for: model) }
                }
            }
            .background(.quaternary.opacity(0.5), in: RoundedRectangle(cornerRadius: 10))

            Text("Recording other people can require their consent. Check the rules where you live.")
                .font(.footnote)
                .foregroundStyle(.secondary)

            HStack {
                Spacer()
                Button("Start Recording") {
                    model.finishSetup()
                    done()
                }
                .keyboardShortcut(.defaultAction)
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
            }
        }
        .padding(24)
        .frame(width: 520)
    }

    private func row(_ symbol: String, _ title: String, _ caption: String, @ViewBuilder trailing: () -> some View) -> some View {
        HStack(alignment: .center, spacing: 12) {
            Image(systemName: symbol).frame(width: 22).foregroundStyle(.secondary).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                Text(caption).font(.footnote).foregroundStyle(.secondary).lineLimit(3).truncationMode(.middle)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 12)
            trailing()
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
    }
}

/// The live transcript, with the state of each input and anything that needs the user's attention.
struct TranscriptView: View {
    @ObservedObject var model: AppModel
    let showWelcome: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            Divider()
            transcript
            Divider()
            footer
        }
        .frame(minWidth: 560, minHeight: 400)
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text(model.headline).font(.headline)
                Text(model.explanation).foregroundStyle(.secondary).lineLimit(2)
                Spacer()
            }
            if model.phase == .failed {
                banner("exclamationmark.triangle.fill", .orange, model.explanation) {
                    if model.problem == .microphoneDenied { Button("Open System Settings") { openMicrophoneSettings() } }
                    Button("Try Again") { model.retry() }
                }
            } else if model.phase == .setup {
                banner("hand.wave.fill", .accentColor, "Finish setup to start recording.") {
                    Button("Set Up…", action: showWelcome)
                }
            } else if let notice = model.notice {
                banner("info.circle.fill", .secondary, notice) {}
            }
            if model.phase == .recording {
                LevelsView(meters: model.meters, showsCallAudio: model.callAudio != .off, inCall: model.inCall)
            }
        }
        .padding(14)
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
        if model.lines.isEmpty {
            ContentUnavailableView("No transcript yet", systemImage: "waveform",
                                   description: Text("What you say appears here a moment after you say it."))
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 6) {
                        ForEach(Array(model.lines.enumerated()), id: \.offset) { index, line in
                            Text(line)
                                .textSelection(.enabled)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .id(index)
                        }
                    }
                    .padding(14)
                }
                .onChange(of: model.lines.count) { proxy.scrollTo(model.lines.count - 1, anchor: .bottom) }
                .onAppear { proxy.scrollTo(model.lines.count - 1, anchor: .bottom) }
            }
        }
    }

    private var footer: some View {
        HStack {
            if model.phase == .recording {
                Button(model.paused ? "Resume" : "Pause") { model.togglePause() }
            }
            Button("Show in Finder") { NSWorkspace.shared.open(model.root.appendingPathComponent("transcripts")) }
            Spacer()
            Text(model.languageSummary).font(.caption).foregroundStyle(.secondary).lineLimit(1)
        }
        .padding(12)
    }
}

/// Input level meters. Observes `Meters` alone, so frequent updates do not redraw the rest of the window.
struct LevelsView: View {
    @ObservedObject var meters: Meters
    let showsCallAudio: Bool
    let inCall: Bool

    var body: some View {
        HStack(spacing: 18) {
            meter("Microphone", meters.mic)
            if showsCallAudio {
                meter("Call audio", meters.system)
                Text(inCall ? "On a call" : "No call detected").font(.caption).foregroundStyle(.secondary)
            }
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

    var body: some View {
        Form {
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
            }
            Section {
                Toggle("Show the floating pill", isOn: $model.showPill)
            } header: {
                Text("Appearance")
            } footer: {
                Text("Jeonsa stays available from the menu bar when the pill is hidden.")
            }
        }
        .formStyle(.grouped)
        .frame(width: 460, height: 720)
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
