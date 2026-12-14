import Foundation

/// The Claude app's own notification that waits for an answer: a permission to approve or a
/// question. It always stands under the notch as "Claude needs you" / "Claude asks", also
/// during a Focus and when the app's notifications are off in Wingmate (spec CQ-8).
enum ClaudeAppQuestion {
    static let appIdentifier = "com.anthropic.claudefordesktop"
    /// Older ones (e.g. read again after a restart) no longer wait.
    static let freshness: TimeInterval = 120

    private static let permissionWords = ["permission", "approve", "approval", "allow", "needs you", "needs your"]
    private static let questionWords = ["question", "asks", "asking", "waiting for", "your input", "your answer", "confirm"]

    /// The notice's title, or nil when the notification does not wait for the user.
    nonisolated static func title(for notification: AppNotification, now: Date) -> String? {
        // Wingmate's own AI usage alerts carry the Claude app's identifier too, with negative ids.
        guard notification.appIdentifier == appIdentifier, notification.id >= 0,
              now.timeIntervalSince(notification.date) < freshness
        else { return nil }
        let text = [notification.title, notification.subtitle, notification.body].joined(separator: " ").lowercased()
        if permissionWords.contains(where: text.contains) { return "Claude needs you" }
        if questionWords.contains(where: text.contains) { return "Claude asks" }
        return nil
    }

    /// The notice: the notification's text in one line.
    nonisolated static func notice(for notification: AppNotification, title: String) -> StickyNotice {
        let parts = [notification.subtitle, notification.body].filter { !$0.isEmpty }
        let text = parts.isEmpty ? notification.title : parts.joined(separator: " · ")
        var notice = StickyNotice(
            title: title, detail: ClaudeQuestionHook.oneLine(text), date: notification.date,
            isQuestion: true, appIdentifier: appIdentifier
        )
        notice.request = ClaudeQuestionHook.requestText(parts.joined(separator: "\n"))
        return notice
    }
}
