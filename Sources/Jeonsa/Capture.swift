import AVFoundation
import CoreAudio
import IOKit

/// The MacBook lid. Always open on Macs without one.
enum Lid {
    static var isClosed: Bool {
        let root = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("IOPMrootDomain"))
        defer { IOObjectRelease(root) }
        let state = IORegistryEntryCreateCFProperty(root, "AppleClamshellState" as CFString, kCFAllocatorDefault, 0)
        return state?.takeRetainedValue() as? Bool ?? false
    }
}

/// Microphone input. Restarts itself when the input device changes (AirPods connecting, for example).
final class MicCapture {
    private let engine = AVAudioEngine()
    private var observer: NSObjectProtocol?
    private var onBuffer: ((AVAudioPCMBuffer) -> Void)?
    private var running = false

    /// Echo cancellation: keeps the other side of a call, played through the speakers, from being picked up
    /// by the microphone and transcribed twice. It costs over 10% CPU (measured), so turn it on only while
    /// system audio is being captured.
    var echoCancel = false {
        didSet { if echoCancel != oldValue, running { try? configure() } }
    }

    func start(onBuffer: @escaping (AVAudioPCMBuffer) -> Void) throws {
        self.onBuffer = onBuffer
        if observer == nil {
            observer = NotificationCenter.default.addObserver(forName: .AVAudioEngineConfigurationChange, object: engine, queue: .main) { [weak self] _ in
                guard let self, self.running else { return }
                try? self.configure()
            }
        }
        running = true
        do {
            try configure()
        } catch {
            running = false
            throw error
        }
    }

    /// Stops capturing and releases the microphone, so the system's recording indicator turns off.
    func stop() {
        running = false
        halt()
    }

    private func halt() {
        engine.inputNode.removeTap(onBus: 0)
        engine.stop()
    }

    private func configure() throws {
        halt()
        guard let onBuffer else { return }
        let input = engine.inputNode
        try input.setVoiceProcessingEnabled(echoCancel)
        if echoCancel {
            // Voice processing lowers other apps' audio; keep that to the minimum.
            input.voiceProcessingOtherAudioDuckingConfiguration = .init(enableAdvancedDucking: false, duckingLevel: .min)
        }
        let format = input.outputFormat(forBus: 0)
        Log.write("Microphone format: \(format), echo cancellation: \(echoCancel)")
        guard format.sampleRate > 0, format.channelCount > 0 else { throw AppError("No microphone was found.") }
        input.installTap(onBus: 0, bufferSize: 4096, format: format) { buffer, _ in
            // Voice processing delivers several channels; the processed voice is the first one.
            onBuffer(buffer.format.channelCount > 1 ? Self.firstChannel(of: buffer) ?? buffer : buffer)
        }
        engine.prepare()
        try engine.start()
    }

    private static func firstChannel(of buffer: AVAudioPCMBuffer) -> AVAudioPCMBuffer? {
        guard let source = buffer.floatChannelData,
              let mono = AVAudioFormat(commonFormat: .pcmFormatFloat32, sampleRate: buffer.format.sampleRate, channels: 1, interleaved: false),
              let output = AVAudioPCMBuffer(pcmFormat: mono, frameCapacity: buffer.frameLength),
              let target = output.floatChannelData else { return nil }
        output.frameLength = buffer.frameLength
        memcpy(target[0], source[0], Int(buffer.frameLength) * MemoryLayout<Float>.size)
        return output
    }
}

/// System audio input (what other apps play), captured with a Core Audio tap inside an aggregate device.
/// Rebuilds itself when the output device or the tap's format changes.
final class SystemCapture {
    private var tapID = AudioObjectID(kAudioObjectUnknown)
    private var aggregateID = AudioObjectID(kAudioObjectUnknown)
    private var procID: AudioDeviceIOProcID?
    private let queue = DispatchQueue(label: "jeonsa.system-audio")
    private var onBuffer: ((AVAudioPCMBuffer) -> Void)?
    private var listening = false
    private var running = false

    func start(onBuffer: @escaping (AVAudioPCMBuffer) -> Void) throws {
        if !listening {
            listening = true
            var address = CoreAudioObject.address(kAudioHardwarePropertyDefaultSystemOutputDevice)
            AudioObjectAddPropertyListenerBlock(AudioObjectID(kAudioObjectSystemObject), &address, queue) { [weak self] _, _ in
                try? self?.rebuild()
            }
        }
        try queue.sync {
            self.onBuffer = onBuffer
            running = true
            do {
                try rebuild()
            } catch {
                running = false
                throw error
            }
        }
    }

    func stop() {
        queue.sync {
            running = false
            teardown()
        }
    }

    private func rebuild() throws {
        teardown()
        guard running, let onBuffer else { return }
        do {
            let description = CATapDescription(stereoGlobalTapButExcludeProcesses: [])
            description.uuid = UUID()
            description.name = "Jeonsa"
            description.isPrivate = true
            description.muteBehavior = .unmuted
            try check(AudioHardwareCreateProcessTap(description, &tapID), "Could not create the system audio tap")

            var streamDescription = try CoreAudioObject.get(tapID, kAudioTapPropertyFormat, AudioStreamBasicDescription())
            guard let format = AVAudioFormat(streamDescription: &streamDescription) else {
                throw AppError("Could not read the system audio format.")
            }
            let outputID = try CoreAudioObject.get(AudioObjectID(kAudioObjectSystemObject), kAudioHardwarePropertyDefaultSystemOutputDevice, AudioObjectID(0))
            let outputUID = try CoreAudioObject.get(outputID, kAudioDevicePropertyDeviceUID, "" as CFString) as String

            let aggregate: [String: Any] = [
                kAudioAggregateDeviceNameKey: "Jeonsa",
                kAudioAggregateDeviceUIDKey: UUID().uuidString,
                kAudioAggregateDeviceMainSubDeviceKey: outputUID,
                kAudioAggregateDeviceIsPrivateKey: true,
                kAudioAggregateDeviceIsStackedKey: false,
                kAudioAggregateDeviceTapAutoStartKey: true,
                kAudioAggregateDeviceSubDeviceListKey: [[kAudioSubDeviceUIDKey: outputUID]],
                kAudioAggregateDeviceTapListKey: [[kAudioSubTapDriftCompensationKey: true, kAudioSubTapUIDKey: description.uuid.uuidString]],
            ]
            try check(AudioHardwareCreateAggregateDevice(aggregate as CFDictionary, &aggregateID), "Could not create the system audio device")
            Log.write("System audio tap format: \(format), output device: \(outputUID)")
            var address = CoreAudioObject.address(kAudioTapPropertyFormat)
            AudioObjectAddPropertyListenerBlock(tapID, &address, queue) { [weak self] _, _ in
                Log.write("System audio tap format changed; rebuilding")
                try? self?.rebuild()
            }
            var logged = false
            try check(AudioDeviceCreateIOProcIDWithBlock(&procID, aggregateID, queue) { _, inputData, _, _, _ in
                let buffers = UnsafeMutableAudioBufferListPointer(UnsafeMutablePointer(mutating: inputData))
                if !logged {
                    logged = true
                    Log.write("System audio input buffers: " + buffers.map { "\($0.mNumberChannels)ch/\($0.mDataByteSize)B" }.joined(separator: ", "))
                }
                // When the output device also has a microphone (AirPods), its input arrives alongside the tap.
                // Use the tap's buffer only. Buffers are valid inside this block; the receiver copies at once.
                if buffers.count > 1, format.isInterleaved,
                   let tapBuffer = buffers.last(where: { $0.mNumberChannels == format.channelCount }) {
                    var single = AudioBufferList(mNumberBuffers: 1, mBuffers: tapBuffer)
                    withUnsafePointer(to: &single) { list in
                        if let buffer = AVAudioPCMBuffer(pcmFormat: format, bufferListNoCopy: list, deallocator: nil) { onBuffer(buffer) }
                    }
                } else if let buffer = AVAudioPCMBuffer(pcmFormat: format, bufferListNoCopy: inputData, deallocator: nil) {
                    onBuffer(buffer)
                }
            }, "Could not connect the system audio input")
            try check(AudioDeviceStart(aggregateID, procID), "Could not start the system audio input")
        } catch {
            teardown()
            throw error
        }
    }

    private func teardown() {
        if aggregateID != kAudioObjectUnknown {
            if let procID {
                AudioDeviceStop(aggregateID, procID)
                AudioDeviceDestroyIOProcID(aggregateID, procID)
            }
            AudioHardwareDestroyAggregateDevice(aggregateID)
        }
        if tapID != kAudioObjectUnknown { AudioHardwareDestroyProcessTap(tapID) }
        procID = nil
        aggregateID = AudioObjectID(kAudioObjectUnknown)
        tapID = AudioObjectID(kAudioObjectUnknown)
    }

    private func check(_ status: OSStatus, _ message: String) throws {
        if status != noErr { throw AppError("\(message) (error \(status)).") }
    }
}

/// Diagnostic log, for checking capture state on a machine you cannot watch. Never contains transcript text.
enum Log {
    static let url = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Logs/Jeonsa.log")
    private static let lock = NSLock()

    static func write(_ message: String) {
        lock.lock()
        defer { lock.unlock() }
        let line = "\(ISO8601DateFormatter().string(from: Date())) \(message)\n"
        if !FileManager.default.fileExists(atPath: url.path) { FileManager.default.createFile(atPath: url.path, contents: nil) }
        guard let handle = try? FileHandle(forWritingTo: url) else { return }
        defer { try? handle.close() }
        _ = try? handle.seekToEnd()
        try? handle.write(contentsOf: Data(line.utf8))
    }

    /// CPU time this process has used so far, in seconds.
    static func cpuSeconds() -> Double {
        var usage = rusage()
        getrusage(RUSAGE_SELF, &usage)
        func seconds(_ t: timeval) -> Double { Double(t.tv_sec) + Double(t.tv_usec) / 1e6 }
        return seconds(usage.ru_utime) + seconds(usage.ru_stime)
    }
}

enum CoreAudioObject {
    static func address(_ selector: AudioObjectPropertySelector) -> AudioObjectPropertyAddress {
        AudioObjectPropertyAddress(mSelector: selector, mScope: kAudioObjectPropertyScopeGlobal, mElement: kAudioObjectPropertyElementMain)
    }

    static func get<T>(_ id: AudioObjectID, _ selector: AudioObjectPropertySelector, _ initial: T) throws -> T {
        var address = address(selector)
        var size = UInt32(MemoryLayout<T>.size)
        var value = initial
        let status = withUnsafeMutablePointer(to: &value) { AudioObjectGetPropertyData(id, &address, 0, nil, &size, $0) }
        if status != noErr { throw AppError("Could not read an audio property (error \(status)).") }
        return value
    }

    /// True while an app other than this one is using the microphone. Used to tell whether a call is in progress.
    // ponytail: dictation and voice memos also count as a call; narrow it to a list of apps if that becomes a problem.
    static func otherProcessUsingMic() -> Bool {
        var address = address(kAudioHardwarePropertyProcessObjectList)
        var size: UInt32 = 0
        let system = AudioObjectID(kAudioObjectSystemObject)
        guard AudioObjectGetPropertyDataSize(system, &address, 0, nil, &size) == noErr else { return false }
        var processes = [AudioObjectID](repeating: 0, count: Int(size) / MemoryLayout<AudioObjectID>.size)
        guard AudioObjectGetPropertyData(system, &address, 0, nil, &size, &processes) == noErr else { return false }
        let ownPID = ProcessInfo.processInfo.processIdentifier
        return processes.contains { process in
            (try? get(process, kAudioProcessPropertyPID, pid_t(0))) != ownPID
                && (try? get(process, kAudioProcessPropertyIsRunningInput, UInt32(0))) == 1
        }
    }
}
