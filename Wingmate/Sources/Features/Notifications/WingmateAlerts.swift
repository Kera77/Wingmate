import SwiftUI

/// What one kind of Wingmate's own pop-up does (spec E-44, E-45).
enum AlertLevel: String, CaseIterable, Sendable {
    case popUp
    /// In the notch's line, only for a new track (spec MU-21).
    case beside
    case quiet
    case off

    var title: String {
        switch self {
        case .popUp: "Pop up"
        case .beside: "Beside the notch"
        case .quiet: "Quiet"
        case .off: "Off"
        }
    }
}

/// Wingmate's own pop-ups, each set per module (spec E-25, E-44, E-46, SY-12b).
enum WingmateAlert: String, CaseIterable, Sendable {
    case memory
    case swap
    case system
    case aiUsage
    case batteries
    case aiAnswered
    case aiFinished
    case track
    case meeting
    case download
    case downloadProgress
    case watch
    case timer
    case pomodoro
    case terminalDone
    case spencer
    case updates

    var title: String {
        switch self {
        case .memory: "Low memory"
        case .swap: "Swap above the limit"
        case .system: "Disk full, Mac slowing down"
        case .aiUsage: "AI usage"
        case .batteries: "Batteries charged"
        case .aiAnswered: "Answer ready"
        case .aiFinished: "AI session finished"
        case .track: "New track"
        case .meeting: "Meeting soon"
        case .download: "Download finished"
        case .downloadProgress: "Download progress"
        case .watch: "Watched area"
        case .timer: "Timer finished"
        case .pomodoro: "Pomodoro phase done"
        case .terminalDone: "Command finished"
        case .spencer: "Layout switch"
        case .updates: "Wingmate updated"
        }
    }

    /// The module it belongs to; nil: Wingmate itself (spec E-46).
    var module: FeatureID? {
        switch self {
        case .memory, .swap, .system: .stats
        case .aiUsage: .claudeUsage
        case .batteries: .battery
        case .aiAnswered: .claudeChat
        case .aiFinished: .claudeSessions
        case .track: .music
        case .meeting: .calendar
        case .download, .downloadProgress: .tray
        case .timer, .pomodoro: .tools
        case .terminalDone: .terminal
        case .spencer, .updates, .watch: nil
        }
    }

    /// The group it is listed under (spec E-44).
    var groupTitle: String {
        switch self {
        case .spencer: "Spencer"
        case .updates: "Wingmate"
        case .watch: "Screenshots"
        default: module?.title ?? "Wingmate"
        }
    }

    /// A new track has nothing to list: it pops up or not (spec E-45).
    var levels: [AlertLevel] {
        switch self {
        case .track: [.popUp, .beside, .off]
        case .downloadProgress: [.popUp, .off]
        default: [.popUp, .quiet, .off]
        }
    }

    /// Shown in this module's options (spec E-48); Batteries and AI Usage are tabs of their host.
    func belongs(to feature: FeatureID) -> Bool {
        module == feature || module?.mergeHost == feature
    }
}

/// One pop-up's Pop up / Quiet / Off (spec E-44, E-48).
struct AlertLevelPicker: View {
    let alert: WingmateAlert
    var preferences: NotificationPreferences

    var body: some View {
        Picker(alert.title, selection: Binding(get: { preferences.level(alert) }, set: { preferences.set(alert, level: $0) })) {
            ForEach(alert.levels, id: \.self) { Text($0.title).tag($0) }
        }
    }
}

/// Settings › Notifications › Pop-ups, grouped by module (spec E-44, E-47).
struct WingmateAlertsSection: View {
    var preferences: NotificationPreferences

    private var groups: [String] {
        WingmateAlert.allCases.map(\.groupTitle).reduce(into: []) { if !$0.contains($1) { $0.append($1) } }
    }

    var body: some View {
        Section {
            ForEach(groups, id: \.self) { group in
                Text(group).font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                ForEach(WingmateAlert.allCases.filter { $0.groupTitle == group }, id: \.self) { alert in
                    AlertLevelPicker(alert: alert, preferences: preferences).padding(.leading, 12)
                }
            }
        } header: {
            Text("Pop-ups")
        } footer: {
            Text("Pop up: drops down at the notch. Beside the notch: the new track stands in the notch's line. "
                + "Quiet: no pop-up, only listed in Notifications (a meeting keeps its "
                + "mark beside the notch). Off: nothing; for the system warnings neither the red dot beside the notch. "
                + "Claude's questions and errors always pop up.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }
}
