import SwiftUI

/// The Teams tab: the web Teams' unread chats, a card with the last messages and a reply field
/// (spec MT-3, MT-4); the Teams notifications when the page can't be read.
struct TeamsTabView: View {
    var teams: TeamsService
    var service: NotificationService
    var isActive = false

    var body: some View {
        if teams.state == .reading, teams.snapshot?.chats.isEmpty == false {
            ChatColumnsView(source: teams, isActive: isActive)
        } else {
            NotificationsFeatureView(
                service: service, isActive: isActive,
                include: { TeamsTabView.isTeams($0) },
                leading: AnyView(hint)
            )
        }
    }

    nonisolated static func isTeams(_ notification: AppNotification) -> Bool {
        // The Calendar's alerts for Teams meetings name its site too.
        notification.appIdentifier.lowercased() != "com.apple.ical" && TeamsPage.isTeamsHost(notification.site)
            || notification.appIdentifier.lowercased().contains("teams")
    }

    private var hint: some View {
        HStack(spacing: 8) {
            Text(hintText)
            if isFolded { Button("Show it in Teams") { teams.showListInTeams() }.foregroundStyle(.white) }
        }
            .buttonStyle(.notch)
            .font(.notch(size: 11))
            .foregroundStyle(Color.white.level(0.5))
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 14)
            .padding(.bottom, 4)
    }

    private var isFolded: Bool { teams.state == .reading && teams.snapshot?.isListFolded == true }

    private var hintText: String {
        if isFolded { return "Teams has its chat list folded." }
        return switch teams.state {
        case .off: "Reading Teams is off (Settings › Chats › Teams)."
        case .noAccess: "Teams needs Accessibility access (Settings › Chats)."
        case .notFound, .reading:
            NSRunningApplication.runningApplications(withBundleIdentifier: TeamsWebReader.appID).isEmpty
                ? "Open Teams in a browser window of its own to read and answer chats here."
                : "Open the Teams window to read and answer chats here."
        case .backgroundTab: "Teams is in a background tab: Settings › Chats › Teams can move it to a window of its own."
        }
    }
}
