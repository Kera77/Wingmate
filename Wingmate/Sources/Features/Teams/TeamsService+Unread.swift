import AppKit

// MARK: - Unread chats while Teams' own chat list is folded (spec MT-24, MT-25)

extension TeamsService {
    /// The unread chats: from the chat list, else from what Teams says elsewhere on its page and the chats
    /// whose notifications came since Teams was last in front.
    func unreadCount(_ notifications: [AppNotification]) -> Int {
        if let snapshot, !snapshot.chats.isEmpty { return snapshot.unread.count }
        return max(snapshot?.statedUnread ?? 0, Self.unreadChats(notifications, since: lastInFront))
    }

    /// Each sender or group counts once.
    nonisolated static func unreadChats(_ notifications: [AppNotification], since seen: Date) -> Int {
        Set(notifications.filter { TeamsTabView.isTeams($0) && $0.date > seen }.map(\.title)).count
    }

    /// Looked at in Teams itself: those notifications are no longer unread.
    func watchTeamsInFront() {
        NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didDeactivateApplicationNotification, object: nil, queue: .main
        ) { note in
            let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
            guard app?.bundleIdentifier == TeamsWebReader.appID else { return }
            MainActor.assumeIsolated { TeamsService.shared.lastInFront = Date() }
        }
    }

    /// Unfolds the chat list in the Teams window; only on the owner's click.
    func showListInTeams() {
        Task {
            let pressed = await Task.detached { () -> Bool in
                guard let page = TeamsWebReader.findPage() else { return false }
                return TeamsWebReader.unfoldList(on: page)
            }.value
            TeamsLog.write(pressed ? "chat list unfolded" : "chat list: no unfold button")
            try? await Task.sleep(for: .seconds(1))
            refresh()
        }
    }
}

extension TeamsWebReader {
    nonisolated static func unfoldList(on page: Page) -> Bool {
        var walker = Walker()
        walker.walk(page.window)
        guard let button = walker.unfoldButton else { return false }
        return AXUIElementPerformAction(button, kAXPressAction as CFString) == .success
    }
}

extension TeamsWebReader.Walker {
    mutating func readSidebar(_ button: AXUIElement, label: String) {
        if TeamsPage.isUnfoldButton(label: label) { unfoldButton = button }
        if let unread = TeamsPage.unread(inNavigation: label) { snapshot.statedUnread = max(snapshot.statedUnread, unread) }
    }
}

extension TeamsPage {
    /// Teams' own button in place of its folded chat list.
    static func isUnfoldButton(label: String) -> Bool { label.lowercased().contains("drag to expand") }

    /// What the Chat button of Teams' navigation says is unread ("Chat, 2 unread"): its number, 1 without one;
    /// nil for another button or with nothing unread.
    static func unread(inNavigation label: String) -> Int? {
        // shortcut: that wording is assumed, nothing was unread when the page was looked at; the notifications count too.
        let text = label.lowercased()
        guard text.hasPrefix("chat") || text.hasPrefix("csevegés") else { return nil }
        if let count = BrowserTabBadges.count(inTitle: label) { return count }
        guard isUnread(label: label) || text.contains(" new") else { return nil }
        return text.firstMatch(of: /\d{1,3}/).flatMap { Int($0.output) } ?? 1
    }
}
