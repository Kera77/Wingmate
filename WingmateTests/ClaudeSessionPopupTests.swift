import Foundation
import Testing
@testable import Wingmate

/// The usage dropped down with the sessions (spec CS-6, CS-7).
@MainActor
struct ClaudeSessionPopupTests {
    private func event(_ name: String, _ id: String = "s1", at date: Date) -> ClaudeSessionEvent {
        let input: [String: Any] = ["hook_event_name": name, "session_id": id, "cwd": "/tmp/wingmate"]
        guard let event = ClaudeSessionEvent(input: input, app: nil, date: date) else { preconditionFailure("bad event") }
        return event
    }

    /// Off unless turned on: a new session drops nothing down by itself (spec CL-43).
    @Test func theDropDownIsOffByDefault() {
        let defaults = UserDefaults(suiteName: "ClaudeSessionPopupTests.\(UUID())") ?? .standard
        #expect(!ClaudeSessionSettings(defaults: defaults).dropsDown)
    }

    @Test func aNewSessionPopsUpAndItsXClosesIt() {
        let service = ClaudeSessionService()
        service.popupEnabled = { true }
        let start = Date()
        service.handle(event("SessionStart", at: start))
        #expect(service.popupShown)
        service.closePopup()
        // The same session's next prompt does not bring it back; a new session does.
        service.handle(event("UserPromptSubmit", at: start.addingTimeInterval(5)))
        #expect(!service.popupShown)
        service.handle(event("UserPromptSubmit", "s2", at: start.addingTimeInterval(6)))
        #expect(service.popupShown)
    }

    @Test func itGoesByItselfAfterAFewSecondsUnlessHovered() {
        let service = ClaudeSessionService()
        service.popupEnabled = { true }
        let start = Date()
        service.handle(event("SessionStart", at: start))
        service.handle(event("UserPromptSubmit", at: start.addingTimeInterval(2)))
        service.checkPopup(now: start.addingTimeInterval(4))
        #expect(service.popupShown)
        // Hovering keeps it; leaving lets it go a few seconds later, even while Claude works.
        service.touchPopup(at: start.addingTimeInterval(5))
        service.checkPopup(now: start.addingTimeInterval(9))
        #expect(service.popupShown)
        service.checkPopup(now: start.addingTimeInterval(12))
        #expect(!service.popupShown)
    }

    @Test func theHoverListsRunningAndJustFinishedSessions() {
        let service = ClaudeSessionService()
        let start = Date()
        service.handle(event("UserPromptSubmit", "a", at: start))
        service.handle(event("UserPromptSubmit", "b", at: start))
        service.handle(event("Stop", "b", at: start))
        #expect(service.running(now: start.addingTimeInterval(60)).count == 2)
        #expect(service.running(now: start.addingTimeInterval(11 * 60)).map(\.id) == ["a"])
        let item = IndicatorItem.sessions(service.running(now: start))
        #expect(item.labelHeight > IndicatorItem.usage([]).labelHeight)
    }
}
