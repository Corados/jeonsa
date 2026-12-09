import AVFoundation
import Foundation

// Only the device inputs are replaced. AppModel, SpeechAnalyzer and TranscriptStore run normally.
enum AVCaptureDevice {
    static func requestAccess(for type: AVMediaType) async -> Bool { true }
}

typealias AudioSink = (AVAudioPCMBuffer) -> Void

final class MicCapture {
    static var sink: AudioSink?
    var echoCancel = false
    func start(onBuffer: @escaping AudioSink) throws { Self.sink = onBuffer }
    func stop() { Self.sink = nil }
}

final class SystemCapture {
    static var sink: AudioSink?
    func start(onBuffer: @escaping AudioSink) throws { Self.sink = onBuffer }
    func stop() { Self.sink = nil }
}

enum Lid {
    static var isClosed = false
}

enum CoreAudioObject {
    static func otherProcessUsingMic() -> Bool { false }
}

enum Log {
    static func write(_ message: String) { print(message) }
    static func cpuSeconds() -> Double { 0 }
}

@main
@MainActor
struct SessionCheck {
    static func main() async throws {
        let args = CommandLine.arguments
        UserDefaults.standard.setVolatileDomain(["notesRoot": args[1], "languages": ["ko-KR"], "callAudio": "always"],
                                               forName: UserDefaults.argumentDomain)
        let model = AppModel()
        let file = model.transcriptFile
        precondition(!FileManager.default.fileExists(atPath: file.path))
        model.begin()
        model.begin()
        try await wait("first session to start") { model.phase == .recording }
        precondition(model.keepsMacAwake, "A long recording would stop when the idle screen locks")
        model.systemWentAway()
        precondition(!model.keepsMacAwake)
        model.systemCameBack()
        precondition(model.keepsMacAwake)
        try await play(args[2], into: MicCapture.sink) { model.meters.mic }
        try await wait("microphone text to appear") { model.entries.contains { $0.text.contains("결제") } }
        try await play(args[3], into: SystemCapture.sink) { model.meters.system }
        model.stop()
        precondition(model.entries.isEmpty && model.phase == .stopping)
        model.begin() // A fast second click while the recognizers are still finishing.
        try await wait("last words to save") { model.phase == .idle }
        precondition(!model.keepsMacAwake)
        precondition(model.entries.isEmpty && MicCapture.sink == nil && SystemCapture.sink == nil)
        precondition(model.meters.mic == -120 && model.meters.system == -120)
        let first = try String(contentsOf: file, encoding: .utf8)
        precondition(first.contains("] Me: ") && first.contains("배포하겠습니다"))
        precondition(first.contains("] Them: ") && first.contains("목요일"))
        precondition(first.components(separatedBy: "\n## ").count == 2)
        let audio = URL(fileURLWithPath: args[1]).appendingPathComponent("recordings")
        let old = audio.appendingPathComponent("2000-01-01")
        try FileManager.default.createDirectory(at: old, withIntermediateDirectories: true)
        for label in ["me", "them"] {
            let saved = try FileManager.default.subpathsOfDirectory(atPath: audio.path).filter { $0.hasSuffix("-\(label).m4a") }
            precondition(saved.count == 1, "Expected one \(label) audio file, found \(saved)")
            let heard = try AVAudioFile(forReading: audio.appendingPathComponent(saved[0]))
            precondition(Double(heard.length) / heard.fileFormat.sampleRate > 1, "The \(label) audio file is nearly empty")
        }

        model.begin()
        try await wait("second session to start") { model.phase == .recording }
        precondition(model.entries.isEmpty)
        precondition(!FileManager.default.fileExists(atPath: old.path), "Audio older than the keep period was not deleted")
        try await play(args[3], into: MicCapture.sink) { model.meters.mic }
        Lid.isClosed = true // Closing the lid ends the session.
        try await wait("second session to finish") { model.phase == .idle }
        Lid.isClosed = false
        let both = try String(contentsOf: model.transcriptFile, encoding: .utf8)
        precondition(both.hasPrefix(first) && model.entries.isEmpty)
        let second = both.dropFirst(first.count)
        precondition(second.hasPrefix("\n## ") && second.contains("] Me: ") && second.contains("목요일"))
    }

    private static func play(_ path: String, into sink: AudioSink?, level: () -> Float) async throws {
        guard let sink else { throw AppError("Test input is closed") }
        let file = try AVAudioFile(forReading: URL(fileURLWithPath: path))
        var sawSignal = false
        while file.framePosition < file.length {
            let buffer = AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: 4096)!
            try file.read(into: buffer)
            sink(buffer)
            if !sawSignal {
                try await Task.sleep(for: .milliseconds(220))
                sawSignal = level() > -70
            }
        }
        precondition(sawSignal, "The input meter stayed empty during speech")
    }

    private static func wait(_ description: String, until ready: () -> Bool) async throws {
        let deadline = Date().addingTimeInterval(30)
        while !ready() {
            guard Date() < deadline else { throw AppError("Timed out waiting for \(description)") }
            try await Task.sleep(for: .milliseconds(25))
        }
    }
}
