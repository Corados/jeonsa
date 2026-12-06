import AVFoundation
import Speech

struct AppError: LocalizedError {
    let message: String
    init(_ message: String) { self.message = message }
    var errorDescription: String? { message }
}

/// One finalized piece of speech.
struct Utterance: Sendable {
    let date: Date
    let text: String
    let confidence: Double
    let language: String
}

/// Live transcription of one audio source (the microphone or system audio).
///
/// Accepts PCM buffers in any format, converts them, and keeps silence away from the speech engine.
/// With several languages it transcribes in all of them at once and keeps, for each stretch of
/// speech, the result from the language with the highest confidence.
///
/// Call `feed` from one thread only. `levelDB` and `isOpen` are read loosely, for display.
final class Transcriber: @unchecked Sendable {
    /// Sound louder than this (dBFS) counts as speech. Tune it to the room's noise floor.
    // ponytail: a plain loudness gate stays open in noisy rooms; swap in a voice-activity model if that matters.
    var thresholdDB: Float
    /// Added to the threshold. Used to reject the residue that echo cancellation leaves while the
    /// other side of a call is playing through the speakers.
    var thresholdBoostDB: Float = 0
    private(set) var levelDB: Float = -120
    private(set) var isOpen = false
    private var peakDB: Float = -120
    /// Wall-clock time of second zero on this source's timeline.
    let epoch: Date

    private let analyzer: SpeechAnalyzer
    private let input: AsyncStream<AnalyzerInput>.Continuation
    private let format: AVAudioFormat
    private let contest: Contest
    private var converter: AVAudioConverter?
    private var resultTasks: [Task<Void, Never>] = []

    // Positions below are frame counts in the engine's format.
    private var captured: Int64 = 0
    private var hasFed = false
    private var lastLoud: Int64 = -1_000_000_000
    private var preroll: [(buffer: AVAudioPCMBuffer, start: Int64)] = []
    private var rate: Int64 { Int64(format.sampleRate) }
    private var hangover: Int64 { rate * 3 / 2 }   // keep feeding for 1.5 s after speech stops
    private var prerollLength: Int64 { rate / 2 }  // replay the 0.5 s before speech so the first syllable survives

    private init(analyzer: SpeechAnalyzer, input: AsyncStream<AnalyzerInput>.Continuation, format: AVAudioFormat,
                 contest: Contest, thresholdDB: Float, epoch: Date) {
        self.epoch = epoch
        self.analyzer = analyzer
        self.input = input
        self.format = format
        self.contest = contest
        self.thresholdDB = thresholdDB
    }

    /// Starts transcribing and calls `onUtterance` for each finalized piece of speech.
    /// `languages` are identifiers such as "ko-KR". The engine caps how many can be loaded at once.
    static func start(languages: [String],
                      thresholdDB: Float = -50,
                      epoch: Date = Date(),
                      onUtterance: @escaping @Sendable (Utterance) -> Void,
                      onError: @escaping @Sendable (Error) -> Void = { _ in }) async throws -> Transcriber {
        var modules: [SpeechTranscriber] = []
        for language in languages {
            guard let locale = await SpeechTranscriber.supportedLocale(equivalentTo: Locale(identifier: language)) else {
                throw AppError("The speech engine on this Mac does not support \(language).")
            }
            modules.append(SpeechTranscriber(locale: locale, transcriptionOptions: [], reportingOptions: [], attributeOptions: [.transcriptionConfidence]))
        }
        guard !modules.isEmpty else { throw AppError("No transcription language is selected.") }
        if let request = try await AssetInventory.assetInstallationRequest(supporting: modules) {
            try await request.downloadAndInstall()
        }
        guard let format = await SpeechAnalyzer.bestAvailableAudioFormat(compatibleWith: modules) else {
            throw AppError("The speech engine did not offer a usable audio format.")
        }
        let analyzer = SpeechAnalyzer(modules: modules)
        let (stream, input) = AsyncStream<AnalyzerInput>.makeStream()
        try await analyzer.start(inputSequence: stream)

        let contest = Contest(lanes: modules.count) { entry in
            onUtterance(Utterance(date: epoch.addingTimeInterval(entry.start), text: entry.text,
                                  confidence: entry.confidence, language: languages[entry.lane]))
        }
        let transcriber = Transcriber(analyzer: analyzer, input: input, format: format, contest: contest, thresholdDB: thresholdDB, epoch: epoch)
        transcriber.resultTasks = modules.enumerated().map { lane, module in
            Task {
                do {
                    for try await result in module.results {
                        // The previous sentence's full stop sometimes arrives at the head of the next result.
                        let text = String(result.text.characters).trimmingCharacters(in: .whitespacesAndNewlines)
                            .drop { ".,。、 ".contains($0) }.description
                        contest.add(lane: lane, start: result.range.start.seconds, end: result.range.end.seconds,
                                    text: text, confidence: confidence(of: result.text))
                    }
                } catch {
                    onError(error)
                }
            }
        }
        return transcriber
    }

    /// Hands over a captured buffer. It is copied during the call, so the caller may reuse it.
    func feed(_ buffer: AVAudioPCMBuffer) {
        guard let converted = convert(buffer) else { return }
        let start = captured
        captured += Int64(converted.frameLength)
        levelDB = Self.rmsDB(converted)
        peakDB = max(peakDB, levelDB)
        if levelDB > thresholdDB + thresholdBoostDB { lastLoud = captured }

        if captured - lastLoud <= hangover {
            if !isOpen {
                isOpen = true
                for item in preroll { yield(item.buffer, at: item.start) }
                preroll.removeAll()
            }
            yield(converted, at: start)
        } else {
            if isOpen { close() }
            preroll.append((converted, start))
            while let first = preroll.first, captured - first.start > prerollLength + Int64(first.buffer.frameLength) {
                preroll.removeFirst()
            }
            // Catch up if the sample clock fell behind the wall clock (sleep, a stalled device).
            let wall = Int64(Date().timeIntervalSince(epoch) * format.sampleRate)
            if wall - captured > rate / 2 {
                captured = wall
                preroll.removeAll()
            }
        }
        contest.settleOverdue()
    }

    /// The loudest level since the last call. For diagnostics.
    func takePeakDB() -> Float {
        defer { peakDB = -120 }
        return peakDB
    }

    /// Makes the engine finalize what it has heard so far. Call when pausing or when input stops.
    func flush() {
        if isOpen { close() }
        preroll.removeAll()
        levelDB = -120
    }

    /// Ends the input and waits until every remaining result has been delivered.
    func finish() async {
        input.finish()
        guard hasFed else {
            // Given no audio at all, the engine never finishes finalizing and its result streams never end.
            // Nothing can be pending, so shut it down without waiting.
            for task in resultTasks { task.cancel() }
            let analyzer = analyzer
            Task { await analyzer.cancelAndFinishNow() }
            return
        }
        try? await analyzer.finalizeAndFinishThroughEndOfInput()
        for task in resultTasks { await task.value }
        contest.settleAll()
    }

    private func close() {
        isOpen = false
        let analyzer = analyzer, contest = contest
        let through = Double(captured) / format.sampleRate
        Task {
            // With no audio following, the last phrase would stay unfinalized, so force it.
            try? await analyzer.finalize(through: nil)
            // Give the finalized results time to arrive, then tell the contest every language is done up to here.
            try? await Task.sleep(for: .milliseconds(500))
            contest.settle(through: through)
        }
    }

    private func yield(_ buffer: AVAudioPCMBuffer, at start: Int64) {
        hasFed = true
        let time = CMTime(value: start, timescale: CMTimeScale(format.sampleRate))
        input.yield(AnalyzerInput(buffer: buffer, bufferStartTime: time))
    }

    private func convert(_ buffer: AVAudioPCMBuffer) -> AVAudioPCMBuffer? {
        if converter?.inputFormat != buffer.format {
            converter = AVAudioConverter(from: buffer.format, to: format)
        }
        guard let converter, buffer.frameLength > 0 else { return nil }
        let capacity = AVAudioFrameCount(Double(buffer.frameLength) * format.sampleRate / buffer.format.sampleRate) + 64
        guard let output = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: capacity) else { return nil }
        var consumed = false
        var error: NSError?
        converter.convert(to: output, error: &error) { _, status in
            if consumed {
                status.pointee = .noDataNow
                return nil
            }
            consumed = true
            status.pointee = .haveData
            return buffer
        }
        return error == nil && output.frameLength > 0 ? output : nil
    }

    /// Mean confidence (0–1) weighted by character count, or 0 when the engine reports none.
    private static func confidence(of text: AttributedString) -> Double {
        var sum = 0.0, count = 0.0
        for run in text.runs {
            guard let value = run.transcriptionConfidence else { continue }
            let length = Double(text[run.range].characters.count)
            sum += value * length
            count += length
        }
        return count > 0 ? sum / count : 0
    }

    private static func rmsDB(_ buffer: AVAudioPCMBuffer) -> Float {
        let count = Int(buffer.frameLength)
        guard count > 0 else { return -120 }
        var sum: Float = 0
        if let samples = buffer.int16ChannelData?[0] {
            for i in 0..<count { let v = Float(samples[i]) / 32768; sum += v * v }
        } else if let samples = buffer.floatChannelData?[0] {
            for i in 0..<count { sum += samples[i] * samples[i] }
        }
        return 10 * log10(max(sum / Float(count), 1e-12))
    }
}

/// Picks, for each stretch of speech, the result from the language ("lane") with the highest confidence.
///
/// A result is judged once every other language has delivered its results for the same stretch.
/// With a single language, results pass straight through.
final class Contest: @unchecked Sendable {
    struct Entry {
        let lane: Int
        let start: Double
        let end: Double
        let text: String
        let confidence: Double
        let arrived = Date()
        var settled = false
    }

    private let lock = NSLock()
    private var entries: [Entry] = []
    private var finalized: [Double]
    private let emit: (Entry) -> Void
    /// Longest wait for the other languages. A language that does not match the speech often delivers nothing at all.
    private let patience: TimeInterval = 4

    init(lanes: Int, emit: @escaping (Entry) -> Void) {
        finalized = Array(repeating: 0, count: lanes)
        self.emit = emit
    }

    func add(lane: Int, start: Double, end: Double, text: String, confidence: Double) {
        settle {
            // The finalization time the engine reports covers results it has not delivered yet,
            // so trust only the end of what actually arrived.
            finalized[lane] = max(finalized[lane], end)
            // Results with punctuation only are not candidates; they still advance the lane.
            if text.contains(where: { $0.isLetter || $0.isNumber }) {
                entries.append(Entry(lane: lane, start: start, end: end, text: text, confidence: confidence))
            }
        }
    }

    /// Declares every language complete up to `time`. Called once the engine has finalized after a pause.
    func settle(through time: Double) {
        settle { finalized = finalized.map { max($0, time) } }
    }

    /// Judges results that have waited long enough. Called continuously while audio flows.
    func settleOverdue() {
        settle {}
    }

    /// Judges everything that is left. Called when the input ends.
    func settleAll() {
        settle { finalized = finalized.map { _ in .infinity } }
    }

    private func settle(_ update: () -> Void) {
        lock.lock()
        update()
        let watermark = finalized.min() ?? 0
        let now = Date()
        var winners: [Entry] = []
        for index in entries.indices where !entries[index].settled {
            let entry = entries[index]
            guard entry.end <= watermark + 0.05 || now.timeIntervalSince(entry.arrived) > patience else { continue }
            entries[index].settled = true
            if isBest(entry) { winners.append(entry) }
        }
        entries.removeAll { $0.settled && now.timeIntervalSince($0.arrived) > 120 }
        lock.unlock()
        for winner in winners.sorted(by: { $0.start < $1.start }) { emit(winner) }
    }

    private func isBest(_ entry: Entry) -> Bool {
        // With several languages on, a non-matching language sometimes leaves a stray result with no rival.
        // ponytail: measured strays scored 0.2–0.6 and correct results 0.85+; lower this if real speech goes missing.
        if finalized.count > 1, entry.confidence < 0.4 { return false }
        let rivals = entries.filter { $0.lane != entry.lane && $0.end > entry.start && $0.start < entry.end }
        guard !rivals.isEmpty else { return true }
        // Average, over this stretch, the best confidence any other language reached at each moment (0 where
        // none has a result). This lets several correct languages jointly beat one language that lumped a
        // multi-language stretch into a single result.
        var total = 0.0, steps = 0.0
        var time = entry.start + 0.05
        while time < entry.end {
            total += rivals.filter { $0.start <= time && time < $0.end }.map(\.confidence).max() ?? 0
            steps += 1
            time += 0.1
        }
        let rival = steps > 0 ? total / steps : rivals.map(\.confidence).max() ?? 0
        return entry.confidence > rival || (entry.confidence == rival && rivals.allSatisfy { $0.lane > entry.lane })
    }
}
