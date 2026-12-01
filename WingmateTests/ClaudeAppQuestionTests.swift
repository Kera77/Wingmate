import Foundation
import Testing
@testable import Wingmate

/// The Claude app's own waiting notifications stand under the notch (spec CQ-8).
@MainActor
struct ClaudeAppQuestionTests {
    private let now = Date(timeIntervalSince1970: 1_000_000)

    private func note(_ title: String, body: String = "", id: Int64 = 7, app: String = ClaudeAppQuestion.appIdentifier,
                      age: TimeInterval = 5) -> AppNotification {
        AppNotification(id: id, appIdentifier: app, title: title, subtitle: "", body: body, date: now.addingTimeInterval(-age))
    }

    @Test func permissionAndQuestionsWait() {
        #expect(ClaudeAppQuestion.title(for: note("Claude", body: "Needs your permission to run Bash"), now: now) == "Claude needs you")
        #expect(ClaudeAppQuestion.title(for: note("Claude has a question"), now: now) == "Claude asks")
    }

    @Test func othersDoNotWait() {
        #expect(ClaudeAppQuestion.title(for: note("Claude responded", body: "Done"), now: now) == nil)
        #expect(ClaudeAppQuestion.title(for: note("Needs your permission", app: "com.apple.mail"), now: now) == nil)
        // Wingmate's own usage alert, and an old record read again.
        #expect(ClaudeAppQuestion.title(for: note("Needs your permission", id: -3), now: now) == nil)
        #expect(ClaudeAppQuestion.title(for: note("Needs your permission", age: 600), now: now) == nil)
    }

    @Test func noticeIsAQuestionOfTheClaudeApp() {
        let notice = ClaudeAppQuestion.notice(for: note("Claude", body: "Allow\nBash?"), title: "Claude needs you")
        #expect(notice.isQuestion && notice.appIdentifier == ClaudeAppQuestion.appIdentifier)
        #expect(notice.detail == "Allow Bash?")
    }
}
