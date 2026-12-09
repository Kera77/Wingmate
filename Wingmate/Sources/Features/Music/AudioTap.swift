import AudioToolbox
import CoreAudio
import Foundation
import os

/// Reading Core Audio object properties.
enum AudioProperty {
    static func address(_ selector: AudioObjectPropertySelector) -> AudioObjectPropertyAddress {
        AudioObjectPropertyAddress(mSelector: selector, mScope: kAudioObjectPropertyScopeGlobal, mElement: kAudioObjectPropertyElementMain)
    }

    static func number(_ object: AudioObjectID, _ selector: AudioObjectPropertySelector) -> UInt32? {
        var address = address(selector)
        var value: UInt32 = 0
        var size = UInt32(MemoryLayout<UInt32>.size)
        return AudioObjectGetPropertyData(object, &address, 0, nil, &size, &value) == noErr ? value : nil
    }

    static func string(_ object: AudioObjectID, _ selector: AudioObjectPropertySelector) -> String? {
        var address = address(selector)
        var value: Unmanaged<CFString>?
        var size = UInt32(MemoryLayout<Unmanaged<CFString>?>.size)
        guard AudioObjectGetPropertyData(object, &address, 0, nil, &size, &value) == noErr, let value else { return nil }
        return value.takeRetainedValue() as String
    }

    static func objects(_ object: AudioObjectID, _ selector: AudioObjectPropertySelector) -> [AudioObjectID] {
        var address = address(selector)
        var size: UInt32 = 0
        guard AudioObjectGetPropertyDataSize(object, &address, 0, nil, &size) == noErr, size > 0 else { return [] }
        var ids = [AudioObjectID](repeating: 0, count: Int(size) / MemoryLayout<AudioObjectID>.size)
        guard AudioObjectGetPropertyData(object, &address, 0, nil, &size, &ids) == noErr else { return [] }
        return ids
    }
}

/// The processes Core Audio knows as sound clients (spec AV-1, MU-15).
@available(macOS 14.2, *)
enum AudioProcesses {
    struct Entry: Equatable, Sendable {
        let object: AudioObjectID
        let bundleID: String
        let isPlaying: Bool
    }

    static func list() -> [Entry] {
        AudioProperty.objects(AudioObjectID(kAudioObjectSystemObject), kAudioHardwarePropertyProcessObjectList).compactMap { object in
            guard let bundleID = AudioProperty.string(object, kAudioProcessPropertyBundleID), !bundleID.isEmpty else { return nil }
            let running = AudioProperty.number(object, kAudioProcessPropertyIsRunningOutput) ?? 0
            return Entry(object: object, bundleID: bundleID, isPlaying: running != 0)
        }
    }

    /// The app's own processes and its helpers: a browser plays from "<its ID>.helper".
    static func belongs(_ processID: String, to appID: String) -> Bool {
        processID == appID || processID.hasPrefix(appID + ".")
    }

    static func objects(ofApp appID: String, in entries: [Entry]) -> [AudioObjectID] {
        entries.filter { belongs($0.bundleID, to: appID) }.map(\.object)
    }
}

/// A Core Audio process tap and the private aggregate device that plays it (spec AV-2, MU-15).
/// `render` gets the tapped sound and the output's buffers on Core Audio's IO thread. Everything
/// goes away when this object does, or with the process.
@available(macOS 14.2, *)
final class ProcessTap {
    typealias Render = @Sendable (UnsafePointer<AudioBufferList>, UnsafeMutablePointer<AudioBufferList>) -> Void

    private var tapID = AudioObjectID(kAudioObjectUnknown)
    private var deviceID = AudioObjectID(kAudioObjectUnknown)
    private var procID: AudioDeviceIOProcID?
    private static let queue = DispatchQueue(label: "Wingmate.audioTap", qos: .userInteractive)

    /// `mutes`: the processes are heard only through this tap.
    init?(processes: [AudioObjectID], mutes: Bool, outputUID: String, render: @escaping Render) {
        let description = CATapDescription(stereoMixdownOfProcesses: processes)
        description.uuid = UUID()
        description.muteBehavior = mutes ? .mutedWhenTapped : .unmuted
        description.isPrivate = true
        var tap = AudioObjectID(kAudioObjectUnknown)
        let status = AudioHardwareCreateProcessTap(description, &tap)
        guard status == noErr else {
            DiagnosticsLog.append("audio", "tap not created (\(status))")
            return nil
        }
        tapID = tap
        guard createDevice(tapUID: description.uuid.uuidString, outputUID: outputUID), start(render) else {
            DiagnosticsLog.append("audio", "tap device not started")
            return nil
        }
    }

    deinit {
        if let procID {
            AudioDeviceStop(deviceID, procID)
            AudioDeviceDestroyIOProcID(deviceID, procID)
        }
        if deviceID != kAudioObjectUnknown { AudioHardwareDestroyAggregateDevice(deviceID) }
        if tapID != kAudioObjectUnknown { AudioHardwareDestroyProcessTap(tapID) }
    }

    private func createDevice(tapUID: String, outputUID: String) -> Bool {
        let description: [String: Any] = [
            kAudioAggregateDeviceNameKey: "Wingmate Tap",
            kAudioAggregateDeviceUIDKey: UUID().uuidString,
            kAudioAggregateDeviceMainSubDeviceKey: outputUID,
            kAudioAggregateDeviceIsPrivateKey: true,
            kAudioAggregateDeviceIsStackedKey: false,
            kAudioAggregateDeviceTapAutoStartKey: true,
            kAudioAggregateDeviceSubDeviceListKey: [[kAudioSubDeviceUIDKey: outputUID]],
            kAudioAggregateDeviceTapListKey: [[kAudioSubTapDriftCompensationKey: true, kAudioSubTapUIDKey: tapUID]]
        ]
        return AudioHardwareCreateAggregateDevice(description as CFDictionary, &deviceID) == noErr
    }

    private func start(_ render: @escaping Render) -> Bool {
        let status = AudioDeviceCreateIOProcIDWithBlock(&procID, deviceID, Self.queue) { _, input, _, output, _ in
            render(input, output)
        }
        guard status == noErr, let procID else { return false }
        return AudioDeviceStart(deviceID, procID) == noErr
    }
}

/// The sample work done on the IO thread: no allocation, no locks held long.
enum TapMath {
    /// The tapped sound into the output at `gain`; above 1 a soft limiter keeps peaks under full scale (spec AV-2).
    static func mix(_ input: UnsafePointer<AudioBufferList>, into output: UnsafeMutablePointer<AudioBufferList>, gain: Float) {
        let sources = UnsafeMutableAudioBufferListPointer(UnsafeMutablePointer(mutating: input))
        var channel = 0
        for target in UnsafeMutableAudioBufferListPointer(output) {
            let width = Int(max(target.mNumberChannels, 1))
            defer { channel += width }
            guard let data = target.mData?.assumingMemoryBound(to: Float.self) else { continue }
            for frame in 0..<(Int(target.mDataByteSize) / (width * 4)) {
                for offset in 0..<width {
                    let value = sample(sources, frame: frame, channel: channel + offset) * gain
                    data[frame * width + offset] = gain > 1 ? limit(value) : value
                }
            }
        }
    }

    /// One sample of any layout: one interleaved buffer, or one buffer per channel.
    static func sample(_ sources: UnsafeMutableAudioBufferListPointer, frame: Int, channel: Int) -> Float {
        guard !sources.isEmpty else { return 0 }
        let buffer = sources[sources.count == 1 ? 0 : channel % sources.count]
        let width = Int(max(buffer.mNumberChannels, 1))
        guard let data = buffer.mData?.assumingMemoryBound(to: Float.self),
              (frame + 1) * width * 4 <= Int(buffer.mDataByteSize) else { return 0 }
        return data[frame * width + channel % width]
    }

    static func frames(_ sources: UnsafeMutableAudioBufferListPointer) -> Int {
        guard let first = sources.first else { return 0 }
        return Int(first.mDataByteSize) / (Int(max(first.mNumberChannels, 1)) * 4)
    }

    /// Unchanged up to 0.8, then bends smoothly toward 1.
    static func limit(_ value: Float) -> Float {
        let size = abs(value)
        guard size > 0.8 else { return value }
        let softened = 0.8 + 0.2 * tanh((size - 0.8) / 0.2)
        return value < 0 ? -softened : softened
    }
}

/// Four bands of the tapped sound for the bars (spec MU-15): one-pole filters at 150 Hz, 600 Hz and
/// 2.5 kHz split bass from treble; only the levels are kept.
final class BandMeter: @unchecked Sendable {
    /// Touched only on the IO thread.
    private var state = SIMD3<Float>.zero
    private let coefficients: SIMD3<Float>
    private let levels = OSAllocatedUnfairLock(initialState: SIMD4<Float>.zero)

    init(sampleRate: Float = 48_000) {
        let cutoffs = SIMD3<Float>(150, 600, 2_500)
        coefficients = SIMD3(1 - exp(-2 * .pi * cutoffs.x / sampleRate), 1 - exp(-2 * .pi * cutoffs.y / sampleRate),
                             1 - exp(-2 * .pi * cutoffs.z / sampleRate))
    }

    var current: SIMD4<Float> { levels.withLock { $0 } }

    func feed(_ input: UnsafePointer<AudioBufferList>) {
        let sources = UnsafeMutableAudioBufferListPointer(UnsafeMutablePointer(mutating: input))
        let count = TapMath.frames(sources)
        guard count > 0 else { return }
        var energy = SIMD4<Float>.zero
        for frame in 0..<count {
            let value = (TapMath.sample(sources, frame: frame, channel: 0) + TapMath.sample(sources, frame: frame, channel: 1)) / 2
            state += coefficients * (SIMD3(repeating: value) - state)
            let bands = SIMD4(state.x, state.y - state.x, state.z - state.y, value - state.z)
            energy += bands * bands
        }
        let rms = (energy / Float(count)).squareRoot()
        levels.withLock { $0 = rms }
    }
}
