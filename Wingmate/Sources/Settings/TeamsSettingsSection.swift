import SwiftUI

/// Settings › Chats › Teams (spec MT-3, MT-7, MT-8).
struct TeamsSettingsSection: View {
    @Bindable var teams: TeamsService

    var body: some View {
        Section {
            Toggle("Read the web Teams", isOn: $teams.isEnabled)
            if teams.isEnabled {
                LabeledContent("Status") {
                    Text(status).foregroundStyle(teams.state == .reading ? .green : .secondary)
                }
                // Teams behind another tab cannot be read (spec MT-13).
                if teams.state == .backgroundTab {
                    Button("Move Teams to its own window") { teams.moveToOwnWindow() }
                }
                // Its chats cannot be read while Teams has the list folded (spec MT-25).
                if isFolded {
                    Button("Show the chat list in Teams") { teams.showListInTeams() }
                }
                LabeledContent("Mute shortcut") {
                    ShortcutRecorder(shortcut: teams.muteShortcut) { teams.muteShortcut = $0 }
                }
                Toggle("Warn when I talk while muted", isOn: $teams.warnsWhenMuted)
            }
        } header: {
            Text("Teams")
        } footer: {
            Text("Reads Teams open in a browser window of its own (Teams must be that window's front tab), through "
                + "Accessibility only: chats, replies and the meeting's controls. Nothing is sent anywhere else. The "
                + "warning checks the microphone's level only while Teams is muted; nothing is recorded.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    private var isFolded: Bool { teams.state == .reading && teams.snapshot?.isListFolded == true }

    private var status: String {
        if isFolded { return "Reading · chat list folded in Teams" }
        return readingStatus
    }

    private var readingStatus: String {
        switch teams.state {
        case .off: "Off"
        case .noAccess: "Needs Accessibility access"
        case .notFound: "No browser window shows Teams"
        case .backgroundTab: "Teams is in a background tab"
        case .reading:
            "Reading · \(teams.snapshot?.unread.count ?? 0) unread" + (teams.meeting != nil ? " · in a meeting" : "")
        }
    }
}
