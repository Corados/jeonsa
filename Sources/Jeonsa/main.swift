import AVFoundation
import AppKit

// `Jeonsa --file recording.wav [--languages ko-KR,en-US] [--realtime]`
// Runs an audio file through the same transcription path, without a microphone, and prints the result.
// Used by check.sh. `--realtime` paces the audio like a live source, which matters when several languages are on.
if let index = CommandLine.arguments.firstIndex(of: "--file"), index + 1 < CommandLine.arguments.count {
    let path = CommandLine.arguments[index + 1]
    Task {
        do {
            let file = try AVAudioFile(forReading: URL(fileURLWithPath: path))
            let epoch = Date()
            let realtime = CommandLine.arguments.contains("--realtime")
            let languages = (CommandLine.arguments.firstIndex(of: "--languages").map { CommandLine.arguments[$0 + 1] } ?? "ko-KR")
                .split(separator: ",").map(String.init)
            let transcriber = try await Transcriber.start(languages: languages, epoch: epoch, onUtterance: { utterance in
                print(String(format: "[+%.1fs] %@ (%.2f) %@", utterance.date.timeIntervalSince(epoch), utterance.language, utterance.confidence, utterance.text))
            }, onError: { error in
                print("Transcription error: \(error.localizedDescription)")
            })
            while file.framePosition < file.length {
                guard let buffer = AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: 4096) else { break }
                try file.read(into: buffer)
                transcriber.feed(buffer)
                if realtime { try await Task.sleep(for: .seconds(Double(buffer.frameLength) / file.processingFormat.sampleRate)) }
            }
            await transcriber.finish()
            exit(0)
        } catch {
            print("Error: \(error.localizedDescription)")
            exit(1)
        }
    }
    dispatchMain()
} else {
    MainActor.assumeIsolated {
        let app = NSApplication.shared
        let delegate = AppDelegate()
        app.delegate = delegate
        app.setActivationPolicy(.accessory)   // no Dock icon: just the floating pill and the menu bar item
        app.run()
    }
}
