import AppKit
import Observation

/// The quick toggles' state and actions (spec QT-1…QT-10).
@MainActor
@Observable
final class QuickToggleService {
    static let shared = QuickToggleService()

    private(set) var states: [QuickToggle: Bool] = [:]
    /// Keep Awake's end; nil while it runs without one (spec QT-3, KA-5).
    var keepAwakeUntil: Date? { KeepAwake.shared.until }
    var keepAwakeUntilTimerEnds: Bool { KeepAwake.shared.untilTimerEnds }
    /// A short line under a tile for a moment: "Click again to empty", "No disks" (spec QT-7, QT-11).
    private(set) var notes: [QuickToggle: String] = [:]

    @ObservationIgnored private var observers: [NSObjectProtocol] = []

    var settings: ToolsSettings { .shared }

    func isOn(_ toggle: QuickToggle) -> Bool {
        switch toggle {
        case .keepAwake: KeepAwake.shared.isOn
        case .automations: AutomationService.shared.isEnabled
        default: states[toggle] ?? false
        }
    }

    func start() {
        guard observers.isEmpty else { return }
        // Changes made elsewhere: the appearance and the default input (spec QT-1).
        let distributed = DistributedNotificationCenter.default()
        observers.append(distributed.addObserver(
            forName: Notification.Name("AppleInterfaceThemeChangedNotification"), object: nil, queue: .main
        ) { _ in MainActor.assumeIsolated { QuickToggleService.shared.refresh() } })
        refresh()
    }

    /// Reads every tile's state again; the Focus and the Finder off the main thread.
    func refresh() {
        states[.darkMode] = UserDefaults.standard.string(forKey: "AppleInterfaceStyle") == "Dark"
        states[.nightShift] = NightShift.isOn
        Task {
            let read = await Task.detached { () -> [QuickToggle: Bool] in
                [
                    .muteMicrophone: Microphone.isMuted(),
                    .doNotDisturb: MacFocus.current() != nil,
                    .hideDock: DockSetting.hides
                ]
            }.value
            for (toggle, value) in read where states[toggle] != value { states[toggle] = value }
        }
    }

    /// A click on the tile, or its shortcut (spec QT-1, QT-4). Returns the new state.
    @discardableResult
    func toggle(_ toggle: QuickToggle) -> Bool {
        if toggle.isNotchControl { return false }
        if toggle.isAction { return run(toggle) }
        let wanted = !isOn(toggle)
        switch toggle {
        case .keepAwake:
            // The last length used, the first time 1 hour (spec KA-2).
            KeepAwake.shared.toggle()
        case .doNotDisturb:
            ShortcutsApp.run(wanted ? settings.dndOnShortcut : settings.dndOffShortcut)
            states[.doNotDisturb] = wanted
        case .darkMode:
            setDarkMode(wanted)
        case .muteMicrophone:
            Microphone.setMuted(wanted)
            states[.muteMicrophone] = wanted
        case .nightShift:
            NightShift.set(wanted)
            states[.nightShift] = wanted
        case .hideDock, .automations:
            setSetting(toggle, wanted)
        case .lockScreen, .displaySleep, .emptyTrash, .ejectDisks, .shortcut:
            break
        case .followMouse, .keyboardLock, .pinNotch, .ipad, .spencer, .cleaner, .focus, .settings, .mixer:
            // Run by the notch's tiles (spec QT-13).
            return false
        }
        return wanted
    }

    /// Switches kept by a setting: the Dock's hiding, all automations (spec AU-9).
    private func setSetting(_ toggle: QuickToggle, _ wanted: Bool) {
        if toggle == .automations { AutomationService.shared.isEnabled = wanted } else { setDockHiding(wanted) }
    }

    /// The action tiles (spec QT-2, QT-7); true when it did something.
    private func run(_ toggle: QuickToggle) -> Bool {
        switch toggle {
        case .lockScreen:
            Task.detached { ScreenLock.lock() }
            return true
        case .displaySleep:
            Task.detached { _ = ProcessRunner.run("/usr/bin/pmset", ["displaysleepnow"], timeout: 5) }
            return true
        case .emptyTrash:
            return emptyTrash()
        case .ejectDisks:
            let count = Disks.ejectAll()
            if count == 0 { show("No disks", on: .ejectDisks, for: 2) }
            return count > 0
        case .shortcut:
            return AppleShortcutsStore.shared.runToolsShortcut()
        default:
            return false
        }
    }

    /// Two clicks within 3 seconds: the first only asks (spec QT-7). True when it empties.
    private func emptyTrash() -> Bool {
        guard notes[.emptyTrash] == Self.clickAgain else {
            show(Self.clickAgain, on: .emptyTrash, for: 3)
            return false
        }
        notes[.emptyTrash] = nil
        Task {
            _ = await AppleScriptRunner.run(Self.emptyTrashScript, log: "tools", what: "empty trash") { _ in true }
            // The large Tray may be showing the Trash, which it cannot watch without Full Disk Access (spec FT-57).
            TrayBrowser.shared.reload()
        }
        return true
    }

    /// Finder's own "Are you sure?" would cancel the scripted emptying (error -128): the two clicks
    /// already asked, so its warning is off while it empties and put back afterwards (spec QT-12).
    nonisolated static let emptyTrashScript = """
        tell application "Finder"
            set warned to warns before emptying of trash
            try
                set warns before emptying of trash to false
                empty trash
                repeat 60 times
                    if (count of items of trash) is 0 then exit repeat
                    delay 0.5
                end repeat
            end try
            set warns before emptying of trash to warned
        end tell
        """

    static let clickAgain = "Click again to empty"

    private func show(_ note: String, on toggle: QuickToggle, for seconds: Double) {
        notes[toggle] = note
        Task { [weak self] in
            try? await Task.sleep(for: .seconds(seconds))
            if self?.notes[toggle] == note { self?.notes[toggle] = nil }
        }
    }

    /// Do Not Disturb works only with its two Shortcuts chosen (spec QT-2).
    var needsSetup: (QuickToggle) -> Bool {
        { [settings] toggle in toggle == .doNotDisturb && (settings.dndOnShortcut.isEmpty || settings.dndOffShortcut.isEmpty) }
    }

    // MARK: - Keep Awake (spec QT-3, KA-1…KA-12)

    func keepAwake(_ length: KeepAwakeLength) { KeepAwake.shared.start(length) }

    func stopKeepingAwake() { KeepAwake.shared.stop(.hand) }

    /// Starts the running length over from now (spec KA-16).
    func restartKeepAwake() { KeepAwake.shared.restart() }

    /// A timer ended: "Until a timer ends" stops (spec QT-3).
    func timerEnded() { KeepAwake.shared.timerEnded() }

    // MARK: - Others

    private func setDarkMode(_ dark: Bool) {
        states[.darkMode] = dark
        let script = "tell application \"System Events\" to tell appearance preferences to set dark mode to \(dark)"
        Task {
            _ = await AppleScriptRunner.run(script, log: "tools", what: "dark mode") { _ in true }
            refresh()
        }
    }

    /// Hiding: no delay before the Dock shows, a quick slide, the Dock restarted; showing: System
    /// Events, without a restart (spec QT-7, QT-22).
    private func setDockHiding(_ hides: Bool) {
        states[.hideDock] = hides
        if hides {
            Task.detached {
                let defaults = "/usr/bin/defaults"
                _ = ProcessRunner.run(defaults, ["write", "com.apple.dock", "autohide", "-bool", "true"])
                _ = ProcessRunner.run(defaults, ["write", "com.apple.dock", "autohide-delay", "-float", "0"])
                _ = ProcessRunner.run(defaults, ["write", "com.apple.dock", "autohide-time-modifier", "-float", "0.25"])
                _ = ProcessRunner.run("/usr/bin/killall", ["Dock"])
                await MainActor.run { DiagnosticsLog.append("tools", "dock hidden without delay") }
                try? await Task.sleep(for: .seconds(1))
                await self.refresh()
            }
            return
        }
        let script = "tell application \"System Events\" to tell dock preferences to set autohide to \(hides)"
        Task {
            _ = await AppleScriptRunner.run(script, log: "tools", what: "dock hiding") { _ in true }
            refresh()
        }
    }
}
