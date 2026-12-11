import AppKit
import CoreAudio
import Foundation

/// The quick toggles' tiles (spec QT-2, QT-7).
enum QuickToggle: String, CaseIterable, Identifiable, Codable, Sendable {
    case keepAwake
    case doNotDisturb
    case darkMode
    case muteMicrophone
    case nightShift
    case lockScreen
    case hideDock
    case displaySleep
    case emptyTrash
    case ejectDisks
    // The controls right of the notch, as tiles too (spec QT-13).
    case followMouse
    case keyboardLock
    case pinNotch
    case ipad
    case spencer
    case cleaner
    case focus
    case settings
    /// Only the Music module's Mixer in the notch (spec QT-20).
    case mixer
    /// The one Apple shortcut put among the Tools (spec AK-13).
    case shortcut
    /// All Settings › Automations rules on or off (spec AU-9).
    case automations

    var id: String { rawValue }

    var title: String {
        switch self {
        case .keepAwake: "Keep Awake"
        case .doNotDisturb: "Do Not Disturb"
        case .darkMode: "Dark Mode"
        case .muteMicrophone: "Mute Microphone"
        case .nightShift: "Night Shift"
        case .lockScreen: "Lock Screen"
        case .hideDock: "Hide Dock"
        case .displaySleep: "Display Sleep"
        case .emptyTrash: "Empty Trash"
        case .ejectDisks: "Eject Disks"
        case .followMouse: "Focus Follows Mouse"
        case .keyboardLock: "Keyboard Lock"
        case .pinNotch: "Pin the Notch"
        case .ipad: "iPad Display"
        case .spencer: "Spencer Layouts"
        case .cleaner: "Cleaner"
        case .focus: "Focus"
        case .settings: "Settings"
        case .mixer: "Mixer"
        case .shortcut: "Shortcut"
        case .automations: "Automations"
        }
    }

    /// The shortcut tile shows its shortcut's name (spec AK-13).
    @MainActor var shownTitle: String {
        self == .shortcut ? AppleShortcutsStore.shared.toolsShortcut?.name ?? title : title
    }

    func symbol(isOn: Bool) -> String {
        switch self {
        case .muteMicrophone: isOn ? "mic.slash.fill" : "mic.fill"
        case .pinNotch: isOn ? "lock.fill" : "lock.open.fill"
        default: Self.symbols[self] ?? "switch.2"
        }
    }

    private static let symbols: [QuickToggle: String] = [
        .keepAwake: "cup.and.saucer.fill", .doNotDisturb: "moon.fill", .darkMode: "circle.lefthalf.filled",
        .nightShift: "sun.horizon.fill", .lockScreen: "lock.fill", .hideDock: "dock.rectangle", .displaySleep: "display",
        .emptyTrash: "trash.fill", .ejectDisks: "eject.fill", .followMouse: "arrow.up.square.fill",
        .keyboardLock: "keyboard.fill", .ipad: "ipad.landscape", .spencer: "rectangle.3.group.fill",
        .cleaner: CleanerGlyph.symbol, .focus: "moon.circle.fill", .settings: "gearshape.fill", .mixer: "slider.vertical.3",
        .shortcut: "square.stack.3d.up.fill", .automations: AutomationMenu.symbol
    ]

    /// The text a HUD announcement writes after a shortcut (spec HA-2).
    func announcement(isOn: Bool) -> String {
        switch self {
        case .muteMicrophone: isOn ? "Microphone muted" : "Microphone on"
        case .keepAwake: isOn ? "Keep Awake on" : "Keep Awake off"
        case .lockScreen: "Locking"
        case .displaySleep: "Display sleeping"
        case .emptyTrash: isOn ? "Emptying the Trash" : "Press again to empty the Trash"
        case .ejectDisks: isOn ? "Ejecting disks" : "No disks to eject"
        case .shortcut: "Shortcut started"
        default: "\(title) \(isOn ? "on" : "off")"
        }
    }

    /// Actions, not switches: no blue "on" state (spec QT-7).
    var isAction: Bool {
        [.lockScreen, .displaySleep, .emptyTrash, .ejectDisks, .spencer, .cleaner, .settings, .mixer, .shortcut].contains(self)
    }

    /// The top-row controls: they act on the notch, so only its tiles run them, without a
    /// global shortcut (spec QT-13).
    var isNotchControl: Bool {
        [.followMouse, .keyboardLock, .pinNotch, .ipad, .spencer, .cleaner, .focus, .settings, .mixer].contains(self)
    }

    /// iPad, Spencer and Focus drop down their menu under the tile, as their buttons do (spec QT-14).
    var opensMenu: Bool { [.ipad, .spencer, .focus].contains(self) }

    /// Night Shift needs a private framework that may be missing (spec QT-2); Spencer only while
    /// installed (spec SL-1).
    @MainActor var isAvailable: Bool {
        switch self {
        case .nightShift: NightShift.isAvailable
        case .spencer: SpencerService.shared.isInstalled
        // Only once a shortcut is put among the Tools (spec AK-13).
        case .shortcut: AppleShortcutsStore.shared.toolsShortcut != nil
        // The per-app volume needs macOS 14.2 (spec AV-1).
        case .mixer: if #available(macOS 14.2, *) { true } else { false }
        default: true
        }
    }
}

/// Night Shift through the private CoreBrightness framework, loaded at run time (spec QT-2).
@MainActor
enum NightShift {
    private static let client: NSObject? = {
        guard Bundle(path: "/System/Library/PrivateFrameworks/CoreBrightness.framework")?.load() == true,
              let type = NSClassFromString("CBBlueLightClient") as? NSObject.Type
        else { return nil }
        return type.init()
    }()

    private typealias StatusFunction = @convention(c) (AnyObject, Selector, UnsafeMutableRawPointer) -> Bool
    private typealias EnableFunction = @convention(c) (AnyObject, Selector, Bool) -> Bool

    static var isAvailable: Bool {
        guard let client else { return false }
        return client.responds(to: NSSelectorFromString("getBlueLightStatus:"))
            && client.responds(to: NSSelectorFromString("setEnabled:"))
    }

    /// Whether it is on now; the status struct starts with `active` and `enabled` flags.
    static var isOn: Bool {
        guard isAvailable, let client else { return false }
        let selector = NSSelectorFromString("getBlueLightStatus:")
        let function = unsafeBitCast(client.method(for: selector), to: StatusFunction.self)
        let status = UnsafeMutableRawPointer.allocate(byteCount: 64, alignment: 8)
        defer { status.deallocate() }
        status.initializeMemory(as: UInt8.self, repeating: 0, count: 64)
        guard function(client, selector, status) else { return false }
        return status.load(fromByteOffset: 1, as: Bool.self)
    }

    static func set(_ isOn: Bool) {
        guard isAvailable, let client else { return }
        let selector = NSSelectorFromString("setEnabled:")
        let function = unsafeBitCast(client.method(for: selector), to: EnableFunction.self)
        _ = function(client, selector, isOn)
    }
}

/// The default input's mute (spec QT-2): the device's own mute, or its volume at 0 where it has none.
enum Microphone {
    private static func address(_ selector: AudioObjectPropertySelector) -> AudioObjectPropertyAddress {
        AudioObjectPropertyAddress(mSelector: selector, mScope: kAudioDevicePropertyScopeInput, mElement: kAudioObjectPropertyElementMain)
    }

    nonisolated static func defaultInput() -> AudioDeviceID? {
        var device = AudioDeviceID(0)
        var size = UInt32(MemoryLayout<AudioDeviceID>.size)
        var property = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDefaultInputDevice, mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        let status = AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &property, 0, nil, &size, &device)
        return status == noErr && device != 0 ? device : nil
    }

    nonisolated static func isMuted() -> Bool {
        guard let device = defaultInput() else { return false }
        var property = address(kAudioDevicePropertyMute)
        if AudioObjectHasProperty(device, &property) {
            var muted = UInt32(0)
            var size = UInt32(MemoryLayout<UInt32>.size)
            if AudioObjectGetPropertyData(device, &property, 0, nil, &size, &muted) == noErr { return muted != 0 }
        }
        return volume(of: device) == 0
    }

    nonisolated static func setMuted(_ muted: Bool) {
        guard let device = defaultInput() else { return }
        var property = address(kAudioDevicePropertyMute)
        var settable: DarwinBoolean = false
        if AudioObjectHasProperty(device, &property), AudioObjectIsPropertySettable(device, &property, &settable) == noErr,
           settable.boolValue {
            var value = UInt32(muted ? 1 : 0)
            AudioObjectSetPropertyData(device, &property, 0, nil, UInt32(MemoryLayout<UInt32>.size), &value)
            return
        }
        // No mute of its own: the volume goes to 0 and comes back to where it was.
        let key = "micVolumeBeforeMute"
        if muted {
            UserDefaults.standard.set(volume(of: device) ?? 1, forKey: key)
            setVolume(0, of: device)
        } else {
            let previous = UserDefaults.standard.object(forKey: key) as? Float32 ?? 1
            setVolume(previous > 0 ? previous : 1, of: device)
        }
    }

    private nonisolated static func volume(of device: AudioDeviceID) -> Float32? {
        var property = address(kAudioDevicePropertyVolumeScalar)
        guard AudioObjectHasProperty(device, &property) else { return nil }
        var value = Float32(0)
        var size = UInt32(MemoryLayout<Float32>.size)
        return AudioObjectGetPropertyData(device, &property, 0, nil, &size, &value) == noErr ? value : nil
    }

    private nonisolated static func setVolume(_ value: Float32, of device: AudioDeviceID) {
        var property = address(kAudioDevicePropertyVolumeScalar)
        var level = value
        AudioObjectSetPropertyData(device, &property, 0, nil, UInt32(MemoryLayout<Float32>.size), &level)
    }
}

/// The Dock's own hiding, read from its settings (spec QT-7).
enum DockSetting {
    nonisolated static var hides: Bool {
        CFPreferencesAppSynchronize("com.apple.dock" as CFString)
        return CFPreferencesCopyAppValue("autohide" as CFString, "com.apple.dock" as CFString) as? Bool ?? false
    }
}

/// The external disks and disk images that can be ejected (spec QT-7).
enum Disks {
    nonisolated static func ejectable() -> [URL] {
        let keys: [URLResourceKey] = [.volumeIsEjectableKey, .volumeIsRemovableKey, .volumeIsInternalKey, .volumeIsLocalKey]
        let volumes = FileManager.default.mountedVolumeURLs(includingResourceValuesForKeys: keys, options: [.skipHiddenVolumes]) ?? []
        return volumes.filter { url in
            guard url.path != "/", let values = try? url.resourceValues(forKeys: Set(keys)), values.volumeIsLocal != false else {
                return false
            }
            return values.volumeIsEjectable == true || values.volumeIsRemovable == true || values.volumeIsInternal == false
        }
    }

    /// Ejects them all; how many there were.
    @MainActor static func ejectAll() -> Int {
        let volumes = ejectable()
        for volume in volumes {
            Task.detached {
                do { try NSWorkspace.shared.unmountAndEjectDevice(at: volume) } catch {
                    DiagnosticsLog.append("tools", "a disk did not eject")
                }
            }
        }
        return volumes.count
    }
}

/// Locks the screen at once, as the Control Centre's Lock Screen does (spec QT-2).
enum ScreenLock {
    private typealias LockFunction = @convention(c) () -> Void

    nonisolated static func lock() {
        if let handle = dlopen("/System/Library/PrivateFrameworks/login.framework/Versions/Current/login", RTLD_LAZY),
           let symbol = dlsym(handle, "SACLockScreenImmediate") {
            unsafeBitCast(symbol, to: LockFunction.self)()
            return
        }
        _ = ProcessRunner.run("/usr/bin/pmset", ["displaysleepnow"], timeout: 5)
    }
}

/// The user's Shortcuts, run by name (spec TM-16, QT-2).
enum ShortcutsApp {
    /// Off the main thread.
    nonisolated static func names() -> [String] {
        guard let result = ProcessRunner.run("/usr/bin/shortcuts", ["list"], timeout: 10), result.succeeded else { return [] }
        let text = String(bytes: result.output, encoding: .utf8) ?? ""
        return text.split(separator: "\n").map { String($0).trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }.sorted()
    }

    static func run(_ name: String) {
        guard !name.isEmpty else { return }
        Task.detached {
            let result = ProcessRunner.run("/usr/bin/shortcuts", ["run", name], timeout: 30)
            if result?.succeeded != true { DiagnosticsLog.append("tools", "shortcut did not run") }
        }
    }
}
