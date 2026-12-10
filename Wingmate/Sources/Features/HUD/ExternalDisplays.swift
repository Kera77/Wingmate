import AppKit
import IOKit

/// External monitors' brightness and speakers over DDC/CI on Apple silicon, through the private
/// IOAVService calls loaded at run time; software dimming where a monitor does not answer (spec H-10…H-13).
@MainActor
@Observable
final class ExternalDisplays {
    static let shared = ExternalDisplays()

    enum Control: String, Sendable {
        case hardware, software, none

        var title: String {
            switch self {
            case .hardware: "Hardware"
            case .software: "Software"
            case .none: "Not supported"
            }
        }
    }

    struct Monitor: Identifiable, Equatable {
        let id: CGDirectDisplayID
        var name: String
        var control: Control
        var brightness: Double
    }

    private(set) var monitors: [Monitor] = []
    /// Dim with software when a monitor does not answer DDC (spec H-11).
    var dimsWithSoftware: Bool {
        didSet {
            UserDefaults.standard.set(dimsWithSoftware, forKey: "displaysSoftwareDimming")
            refresh()
        }
    }

    @ObservationIgnored private var services: [CGDirectDisplayID: DDCService] = [:]
    @ObservationIgnored private var observer: Any?

    init() {
        dimsWithSoftware = UserDefaults.standard.object(forKey: "displaysSoftwareDimming") as? Bool ?? true
    }

    func start() {
        guard observer == nil else { return }
        observer = NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main
        ) { _ in MainActor.assumeIsolated { ExternalDisplays.shared.refresh() } }
        refresh()
    }

    /// Finds the external monitors and asks each once whether it answers DDC (spec H-10).
    func refresh() {
        let externals = NSScreen.screens.compactMap { screen -> (CGDirectDisplayID, String)? in
            // An iPad's brightness cannot be set from the Mac: it is left out (spec H-16).
            guard let id = ScreenCapture.displayID(of: screen), CGDisplayIsBuiltin(id) == 0,
                  !SidecarDisplay.isTablet(screen) else { return nil }
            return (id, screen.localizedName)
        }
        let avServices = DDCService.externalServices()
        services = [:]
        // shortcut: matched by order when several monitors are connected; upgrade to EDID matching if it mixes them up.
        for (index, display) in externals.enumerated() where avServices.indices.contains(index) {
            services[display.0] = avServices[index]
        }
        let names = UserDefaults.standard.dictionary(forKey: "displayNames") as? [String: String] ?? [:]
        monitors = externals.map { id, name in
            let read = services[id]?.read(0x10)
            let control: Control = read != nil ? .hardware : dimsWithSoftware ? .software : .none
            let level = read.map { Double($0.current) / Double(max($0.maximum, 1)) } ?? SoftwareDimming.level(of: id)
            return Monitor(id: id, name: names[String(id)] ?? name, control: control, brightness: level)
        }
        DiagnosticsLog.append("displays", monitors.map(\.control.rawValue).joined(separator: ",").isEmpty
            ? "no external monitor" : "external: " + monitors.map(\.control.rawValue).joined(separator: ","))
    }

    func rename(_ id: CGDirectDisplayID, to name: String) {
        var names = UserDefaults.standard.dictionary(forKey: "displayNames") as? [String: String] ?? [:]
        names[String(id)] = name.isEmpty ? nil : name
        UserDefaults.standard.set(names, forKey: "displayNames")
        if let index = monitors.firstIndex(where: { $0.id == id }) { monitors[index].name = name }
    }

    /// The external monitor under the pointer, if it can be dimmed.
    func monitorUnderPointer() -> Monitor? {
        let point = NSEvent.mouseLocation
        guard let screen = NSScreen.screens.first(where: { $0.frame.contains(point) }),
              let id = ScreenCapture.displayID(of: screen) else { return nil }
        return monitors.first { $0.id == id && $0.control != .none }
    }

    func setBrightness(_ level: Double, of id: CGDirectDisplayID) {
        guard let index = monitors.firstIndex(where: { $0.id == id }) else { return }
        let level = min(max(level, 0), 1)
        monitors[index].brightness = level
        switch monitors[index].control {
        case .hardware: services[id]?.write(0x10, value: UInt16((level * 100).rounded()))
        case .software: SoftwareDimming.set(level, on: id)
        case .none: break
        }
    }

    // MARK: - Speakers (spec H-12)

    /// A monitor that plays the sound and takes its volume over DDC.
    var speakerMonitor: Monitor? {
        guard let device = VolumeControl.defaultOutputDevice(), VolumeControl.isDisplayOutput(device) else { return nil }
        return monitors.first { $0.control == .hardware }
    }

    func volume(of id: CGDirectDisplayID) -> Double? {
        services[id]?.read(0x62).map { Double($0.current) / Double(max($0.maximum, 1)) }
    }

    func setVolume(_ level: Double, of id: CGDirectDisplayID) {
        services[id]?.write(0x62, value: UInt16((min(max(level, 0), 1) * 100).rounded()))
    }

    /// Back to the monitors' own colours (spec H-11).
    func restore() {
        SoftwareDimming.restore()
    }
}

/// One monitor's DDC/CI line (VESA MCCS over I²C, address 0x37).
final class DDCService: @unchecked Sendable {
    private typealias Create = @convention(c) (CFAllocator?, io_service_t) -> Unmanaged<AnyObject>?
    private typealias ReadWrite = @convention(c) (AnyObject, UInt32, UInt32, UnsafeMutableRawPointer, UInt32) -> IOReturn

    nonisolated(unsafe) private static let handle = dlopen("/System/Library/Frameworks/IOKit.framework/IOKit", RTLD_LAZY)
    nonisolated(unsafe) private static let create: Create? = dlsym(handle, "IOAVServiceCreateWithService")
        .map { unsafeBitCast($0, to: Create.self) }
    nonisolated(unsafe) private static let writeI2C: ReadWrite? = dlsym(handle, "IOAVServiceWriteI2C")
        .map { unsafeBitCast($0, to: ReadWrite.self) }
    nonisolated(unsafe) private static let readI2C: ReadWrite? = dlsym(handle, "IOAVServiceReadI2C")
        .map { unsafeBitCast($0, to: ReadWrite.self) }

    private let service: AnyObject
    /// One write at a time, the newest value winning: at most about ten a second (spec H-10).
    private let queue = DispatchQueue(label: "wingmate.ddc")
    private let lock = NSLock()
    private var pending: [UInt8: UInt16] = [:]

    private init(service: AnyObject) {
        self.service = service
    }

    /// The external displays' AV services, in the registry's order.
    static func externalServices() -> [DDCService] {
        guard let create else { return [] }
        var iterator: io_iterator_t = 0
        guard IOServiceGetMatchingServices(kIOMainPortDefault, IOServiceMatching("DCPAVServiceProxy"), &iterator) == KERN_SUCCESS
        else { return [] }
        defer { IOObjectRelease(iterator) }
        var found: [DDCService] = []
        var entry = IOIteratorNext(iterator)
        while entry != 0 {
            let location = IORegistryEntryCreateCFProperty(entry, "Location" as CFString, kCFAllocatorDefault, 0)?
                .takeRetainedValue() as? String
            if location == "External", let service = create(kCFAllocatorDefault, entry)?.takeRetainedValue() {
                found.append(DDCService(service: service))
            }
            IOObjectRelease(entry)
            entry = IOIteratorNext(iterator)
        }
        return found
    }

    /// A VCP value now and its maximum; nil when the monitor does not answer.
    func read(_ code: UInt8) -> (current: UInt16, maximum: UInt16)? {
        guard let writeI2C = Self.writeI2C, let readI2C = Self.readI2C else { return nil }
        var request: [UInt8] = [0x82, 0x01, code, 0]
        request[3] = 0x6E ^ 0x51 ^ request[0] ^ request[1] ^ request[2]
        var reply = [UInt8](repeating: 0, count: 12)
        for _ in 0..<2 {
            guard Self.transfer(writeI2C, service, &request) else { continue }
            usleep(50_000)
            guard Self.transfer(readI2C, service, &reply) else { continue }
            // 0x6E 0x88 0x02 result code type max-high max-low current-high current-low checksum
            guard reply[2] == 0x02, reply[3] == 0, reply[4] == code else { continue }
            let maximum = UInt16(reply[6]) << 8 | UInt16(reply[7])
            let current = UInt16(reply[8]) << 8 | UInt16(reply[9])
            return maximum > 0 ? (current, maximum) : nil
        }
        return nil
    }

    /// One I²C transfer to the monitor's DDC address.
    private static func transfer(_ call: ReadWrite, _ service: AnyObject, _ bytes: inout [UInt8]) -> Bool {
        let count = UInt32(bytes.count)
        return bytes.withUnsafeMutableBytes { buffer in
            guard let base = buffer.baseAddress else { return false }
            return call(service, 0x37, 0x51, base, count) == kIOReturnSuccess
        }
    }

    func write(_ code: UInt8, value: UInt16) {
        lock.withLock { pending[code] = value }
        queue.async { [self] in
            guard let value = lock.withLock({ pending.removeValue(forKey: code) }), let writeI2C = Self.writeI2C else { return }
            var data: [UInt8] = [0x84, 0x03, code, UInt8(value >> 8), UInt8(value & 0xFF), 0]
            data[5] = data[0..<5].reduce(0x6E ^ 0x51) { $0 ^ $1 }
            _ = Self.transfer(writeI2C, service, &data)
            usleep(100_000)
        }
    }
}

/// Dims a monitor through its colour table when DDC does not reach it (spec H-11).
enum SoftwareDimming {
    @MainActor private static var levels: [CGDirectDisplayID: Double] = [:]

    @MainActor static func level(of id: CGDirectDisplayID) -> Double { levels[id] ?? 1 }

    @MainActor static func set(_ level: Double, on id: CGDirectDisplayID) {
        levels[id] = level
        // Never fully black: 10 % stays, so the screen can always be seen.
        let top = CGGammaValue(0.1 + 0.9 * level)
        CGSetDisplayTransferByFormula(id, 0, top, 1, 0, top, 1, 0, top, 1)
    }

    @MainActor static func restore() {
        guard !levels.isEmpty else { return }
        levels = [:]
        CGDisplayRestoreColorSyncSettings()
    }
}
