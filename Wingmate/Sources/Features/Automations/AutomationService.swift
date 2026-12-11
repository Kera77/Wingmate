import AppKit
import Foundation
import Observation

/// Runs the Settings › Automations rules (spec AU-1…AU-7).
@MainActor
@Observable
final class AutomationService {
    static let shared = AutomationService()
    private static let key = "automationRules"
    static let checkInterval: TimeInterval = 20

    var rules: [AutomationRule] {
        didSet { save() }
    }

    /// All rules at once, on by default (spec AU-9).
    var isEnabled = UserDefaults.standard.object(forKey: AutomationService.enabledKey) as? Bool ?? true {
        didSet { UserDefaults.standard.set(isEnabled, forKey: Self.enabledKey) }
    }
    private static let enabledKey = "automationsOn"

    @ObservationIgnored private weak var notch: NotchManager?
    @ObservationIgnored private var calendar: CalendarService?
    @ObservationIgnored private var lastCheck = Date()
    @ObservationIgnored private var screenCount = NSScreen.screens.count
    @ObservationIgnored private var timer: Timer?
    @ObservationIgnored private var observers: [NSObjectProtocol] = []

    private init() {
        let data = UserDefaults.standard.data(forKey: Self.key)
        rules = data.flatMap { try? JSONDecoder().decode([AutomationRule].self, from: $0) } ?? []
    }

    private func save() {
        guard let data = try? JSONEncoder().encode(rules) else { return }
        UserDefaults.standard.set(data, forKey: Self.key)
    }

    /// Only new events count from here on (spec AU-4).
    func start(calendar: CalendarService, notch: NotchManager) {
        guard timer == nil else { return }
        self.calendar = calendar
        self.notch = notch
        lastCheck = Date()
        let workspace = NSWorkspace.shared.notificationCenter
        for (name, when) in [(NSWorkspace.didLaunchApplicationNotification, AutomationRule.When.appOpens),
                             (NSWorkspace.didTerminateApplicationNotification, .appQuits)] {
            observers.append(workspace.addObserver(forName: name, object: nil, queue: .main) { note in
                let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
                let bundleID = app?.bundleIdentifier
                MainActor.assumeIsolated { AutomationService.shared.fire(when, app: bundleID) }
            })
        }
        observers.append(NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main
        ) { _ in
            MainActor.assumeIsolated { AutomationService.shared.screensChanged() }
        })
        PowerMonitor.shared.listeners.append { old, new in
            if old.onBattery != new.onBattery { AutomationService.shared.fire(new.onBattery ? .chargerOff : .chargerOn) }
            if old.locked, !new.locked { AutomationService.shared.fire(.unlocked) }
        }
        timer = RepeatingTimer.start(every: Self.checkInterval) { AutomationService.shared.checkClock() }
    }

    private func screensChanged() {
        let count = NSScreen.screens.count
        defer { screenCount = count }
        if count > screenCount { fire(.displayAdded) }
        if count < screenCount { fire(.displayRemoved) }
    }

    /// Times of day and meetings passed since the last look (spec AU-2, AU-4).
    private func checkClock() {
        let now = Date(), last = lastCheck
        lastCheck = now
        let timed = rules.filter { $0.when == .time }
        for rule in timed {
            let moments = Set([last, now].compactMap { AutomationClock.moment(minutes: rule.minutes, on: $0) })
            if moments.contains(where: { AutomationClock.crossed($0, after: last, upTo: now) }) { run(rule) }
        }
        let meetings = (calendar?.events ?? []).filter { !$0.isAllDay }
        if meetings.contains(where: { AutomationClock.crossed($0.start, after: last, upTo: now) }) { fire(.meetingStarts) }
        if meetings.contains(where: { AutomationClock.crossed($0.end, after: last, upTo: now) }) { fire(.meetingEnds) }
    }

    /// The settings and the notch's menu show a rule as one line.
    static func title(of rule: AutomationRule) -> String {
        "\(rule.when.title) → \(rule.action.title)"
    }

    func fire(_ event: AutomationRule.When, app: String? = nil) {
        for rule in rules where event != .time && rule.matches(event, app: app) { run(rule) }
    }

    private func run(_ rule: AutomationRule) {
        guard isEnabled, rule.isOn, rule.isComplete else { return }
        DiagnosticsLog.append("automation", "\(rule.when.logText) → \(rule.action.logText)")
        switch rule.action {
        case .focusOn:
            guard let mode = FocusModeService.shared.modes.first(where: { $0.name == rule.target }) else { return }
            FocusModeService.shared.turnOn(mode, for: .untilOff)
        case .focusOff:
            FocusModeService.shared.turnOff()
        case .shortcut:
            ShortcutsApp.run(rule.target)
        case .module:
            // The notch under the pointer.
            if let feature = FeatureID(rawValue: rule.target) { notch?.controllerUnderPointer()?.open(feature, pinned: false) }
        case .openApp:
            guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: rule.target) else { return }
            NSWorkspace.shared.openApplication(at: url, configuration: NSWorkspace.OpenConfiguration())
        case .spencer:
            SpencerService.shared.restore(rule.target)
        }
    }
}
