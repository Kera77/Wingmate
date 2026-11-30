import Foundation
import Testing
@testable import Wingmate

/// "Claude finished": gone on the session's next prompt, the session's name and the answer's
/// first lines when swiped down (spec CN-19, CN-20).
@MainActor
struct FinishedSessionNoticeTests {
    private func finished(_ session: String, at date: Date) -> StickyNotice {
        var notice = StickyNotice(title: "Claude finished", detail: "Wingmate", date: date)
        notice.sessionID = session
        notice.answer = "Done"
        return notice
    }

    @Test func theSessionsNextPromptTakesItsNoticeAway() {
        let service = NoticeService()
        let start = Date()
        service.showFinished(finished("a", at: start))
        service.promptGiven(session: "b", at: start.addingTimeInterval(1))
        #expect(service.notice?.sessionID == "a")
        service.promptGiven(session: "a", at: start.addingTimeInterval(2))
        #expect(service.notice == nil)
    }

    @Test func theNoticeUnderneathGoesToo() {
        let service = NoticeService()
        let start = Date()
        service.showFinished(finished("a", at: start))
        service.show(StickyNotice(title: "Downloaded", detail: "x", date: start, sourceName: "Downloads"))
        #expect(service.second?.sessionID == "a")
        service.promptGiven(session: "a", at: start.addingTimeInterval(1))
        #expect(service.second == nil)
        #expect(service.notice?.title == "Downloaded")
    }

    @Test func aPromptBeforeTheNoticeKeepsItAway() {
        let service = NoticeService()
        let start = Date()
        service.promptGiven(session: "a", at: start.addingTimeInterval(1))
        service.showFinished(finished("a", at: start))
        #expect(service.notice == nil)
        service.showFinished(finished("a", at: start.addingTimeInterval(5)))
        #expect(service.notice != nil)
    }

    @Test func theSessionNameIsTheNewestTitle() {
        let text = [
            #"{"type":"ai-title","aiTitle":"Old  name","sessionId":"s"}"#,
            #"{"type":"user","message":{"role":"user","content":"Hi"}}"#,
            #"{"type":"ai-title","aiTitle":"Switcher speed","sessionId":"s"}"#
        ].joined(separator: "\n")
        #expect(ClaudeTranscript.sessionName(in: text) == "Switcher speed")
        #expect(ClaudeTranscript.sessionName(in: #"{"type":"user"}"#) == nil)
    }

    @Test func theAnswerKeepsItsFirstThreeLines() {
        let answer = "## Done\n\n```swift\nlet a = 1\n```\n- **First** point\nSecond\nThird"
        #expect(ClaudeSessionActivity.firstLines(answer, count: 3) == "Done\nlet a = 1\nFirst point")
        #expect(ClaudeSessionActivity.firstLines("  \n", count: 3) == nil)
    }

    @Test func theRowsGrowWithTheAnswer() {
        var notice = StickyNotice(title: "Claude finished", detail: "W", date: Date())
        notice.sessionName = "Name"
        let nameOnly = NoticeTaskRows.height(of: notice)
        notice.answer = "One"
        let oneLine = NoticeTaskRows.height(of: notice)
        notice.answer = "One\nTwo\nThree"
        let threeLines = NoticeTaskRows.height(of: notice)
        #expect(nameOnly < oneLine)
        #expect(oneLine < threeLines)
        #expect(notice.hasDetails)
        #expect(notice.isAIFinished)
    }
}
