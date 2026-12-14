import Foundation

/// Other apps' notifications are not calls (spec P-10): a calendar invitation also has
/// "Accept" and "Decline", so the call watch asks what arrived lately.
extension NotificationService {
    /// Apps whose notifications may be the call itself.
    static let callApps: Set<String> = ["com.apple.facetime", "com.apple.mobilephone", "com.apple.telephonyutilities"]
    private static let titleLifetime: TimeInterval = 120

    func rememberTitle(of notification: AppNotification, now: Date = Date()) {
        let app = (notification.sourceIdentifier ?? notification.appIdentifier).lowercased()
        guard !Self.callApps.contains(app), let key = BannerMatcher.keys(for: notification).first else { return }
        recentTitles = recentTitles.filter { now.timeIntervalSince($0.date) < Self.titleLifetime } + [(key, now)]
    }

    /// Titles of other apps' notifications of the last two minutes.
    func recentNotificationTitles(now: Date = Date()) -> [String] {
        recentTitles.filter { now.timeIntervalSince($0.date) < Self.titleLifetime }.map(\.key)
    }
}
