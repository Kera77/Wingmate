import Foundation
import Testing
@testable import Wingmate

/// Copilot and Cursor sessions (spec CS-35, CS-36).
@MainActor
struct OtherAgentsTests {
    @Test func projectNames() {
        #expect(OtherAgentLogs.projectName(inEvents: #"{"type":"session.start","data":{"context":{"cwd":"/Users/me/Code/app"}}}"#) == "app")
        #expect(OtherAgentLogs.projectName(inEvents: "{}") == nil)
        #expect(OtherAgentLogs.cursorProject("Users-me-Code-wingmate") == "wingmate")
    }

    @Test func tellsWhenATurnEnds() {
        let service = OtherAgentService()
        var told: [String] = []
        service.announce = { told.append($0.title) }
        let start = Date()
        let working = OtherAgentSession(id: "cursor:a", agent: .cursor, project: "app", lastWritten: start)
        service.update([working], now: start.addingTimeInterval(5))
        #expect(told.isEmpty)
        service.update([working], now: start.addingTimeInterval(65))
        #expect(told == ["Cursor finished"])
    }
}
