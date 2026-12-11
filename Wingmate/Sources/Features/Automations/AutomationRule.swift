import Foundation

/// One "When… do…" rule of Settings › Automations (spec AU-1…AU-3). Flat, so the settings
/// pickers bind straight to it.
struct AutomationRule: Codable, Identifiable, Equatable, Sendable {
    enum When: String, Codable, CaseIterable, Identifiable, Sendable {
        case time, appOpens, appQuits, chargerOn, chargerOff, displayAdded, displayRemoved, unlocked, meetingStarts, meetingEnds

        var id: String { rawValue }

        var title: String {
            switch self {
            case .time: "At a time every day"
            case .appOpens: "An app opens"
            case .appQuits: "An app quits"
            case .chargerOn: "The charger is connected"
            case .chargerOff: "The charger is disconnected"
            case .displayAdded: "A display is connected"
            case .displayRemoved: "A display is disconnected"
            case .unlocked: "The Mac is unlocked"
            case .meetingStarts: "A meeting starts"
            case .meetingEnds: "A meeting ends"
            }
        }

        /// The log line's words: kinds only, never names (spec AU-6).
        var logText: String {
            switch self {
            case .time: "time"
            case .appOpens: "app opens"
            case .appQuits: "app quits"
            case .chargerOn: "charger connected"
            case .chargerOff: "charger disconnected"
            case .displayAdded: "display connected"
            case .displayRemoved: "display disconnected"
            case .unlocked: "unlocked"
            case .meetingStarts: "meeting starts"
            case .meetingEnds: "meeting ends"
            }
        }

        var needsApp: Bool { self == .appOpens || self == .appQuits }
    }

    enum Action: String, Codable, CaseIterable, Identifiable, Sendable {
        case focusOn, focusOff, shortcut, module, openApp, spencer

        var id: String { rawValue }

        var title: String {
            switch self {
            case .focusOn: "Turn on a Focus"
            case .focusOff: "Turn off the Focus"
            case .shortcut: "Run a shortcut"
            case .module: "Open a module"
            case .openApp: "Open an app"
            case .spencer: "Restore a Spencer layout"
            }
        }

        var logText: String {
            switch self {
            case .focusOn: "focus on"
            case .focusOff: "focus off"
            case .shortcut: "run shortcut"
            case .module: "open module"
            case .openApp: "open app"
            case .spencer: "spencer layout"
            }
        }

        /// What the rule's `target` names; nil when the action needs nothing (spec AU-5).
        var choice: String? {
            switch self {
            case .focusOn: "a Focus"
            case .focusOff: nil
            case .shortcut: "a shortcut"
            case .module: "a module"
            case .openApp: "an app"
            case .spencer: "a layout"
            }
        }
    }

    var id = UUID()
    var isOn = true
    var when: When = .time
    /// The app's bundle id for the app triggers.
    var app = ""
    /// Minutes after midnight for the time trigger.
    var minutes = 9 * 60
    var action: Action = .focusOn
    /// The Focus, shortcut or layout name, the module's raw value or the app's bundle id.
    var target = ""

    /// Both parts are set, so the rule can run (spec AU-5).
    var isComplete: Bool {
        (!when.needsApp || !app.isEmpty) && (action.choice == nil || !target.isEmpty)
    }

    /// The rule runs for this event (spec AU-2, AU-5).
    func matches(_ event: When, app bundleID: String? = nil) -> Bool {
        isOn && isComplete && when == event && (!event.needsApp || app == bundleID)
    }
}

/// When the clock-like triggers fire: once, for a moment passed since the last look, and at most
/// `lateness` late, so a long sleep skips it (spec AU-4).
enum AutomationClock {
    static let lateness: TimeInterval = 5 * 60

    static func crossed(_ moment: Date, after last: Date, upTo now: Date) -> Bool {
        last < moment && moment <= now && now.timeIntervalSince(moment) <= lateness
    }

    /// Today's moment for a time rule.
    static func moment(minutes: Int, on day: Date, calendar: Calendar = .current) -> Date? {
        calendar.date(bySettingHour: minutes / 60, minute: minutes % 60, second: 0, of: day)
    }
}
