import AppKit

extension AppDelegate {
    /// The badges beside the notch, with Gmail's count from Mail (spec GM-7) and the highlighted
    /// Beeper networks' badges of their own (spec BP-14).
    func startBadges() {
        services.badges.labelOverride = { [weak notifications = services.notifications] app, dock in
            notifications?.mailBadgeLabel(for: app) ?? notifications?.chatBadgeLabel(for: app, dock: dock)
        }
        services.notifications.hasGmailBadge = { [weak badges = services.badges] in
            badges?.apps.contains { $0.isEnabled && NotificationService.isGmailApp($0) } ?? false
        }
        services.badges.beeperNetworks = { [weak beeper = services.beeper] in beeper?.highlightedNetworks ?? [] }
        services.badges.beeperNetworkUnread = { [weak beeper = services.beeper] in beeper?.unreadTotal(network: $0) ?? 0 }
        services.badges.teamsWebUnread = { [weak notifications = services.notifications] in
            TeamsService.shared.isEnabled ? TeamsService.shared.unreadCount(notifications?.recent ?? []) : nil
        }
        services.badges.removeBeeperNetwork = { [weak beeper = services.beeper] in beeper?.setHighlighted($0, false) }
        services.badges.start()
    }
}
