import Foundation
import Testing
@testable import Wingmate

struct AIUsageNotchTests {
    /// Spec CL-20: ChatGPT's weekly window never stands in for its session; the AI in use is
    /// shown, each AI pinned on its own, and both at once get a ring each.
    @Test @MainActor func activeAIIsShownAndEachPinsOnItsOwn() {
        let defaults = UserDefaults(suiteName: "WingmateTests-\(UUID().uuidString)") ?? .standard
        let service = ClaudeUsageService(settings: AppSettings(defaults: defaults)) { _, _ in }
        service.setLoadedState([UsageLimit(id: "five_hour", title: "Session (5 hr)", utilization: 75, resetsAt: nil)])
        service.setChatGPT([
            UsageLimit(id: "gpt_primary", title: "ChatGPT · 5 hours", utilization: 72, resetsAt: nil),
            UsageLimit(id: "gpt_secondary", title: "ChatGPT · week", utilization: 95, resetsAt: nil)
        ], written: Date())
        // Only Codex is in use: ChatGPT's session, not its weekly 95 %, and not Claude's.
        #expect(service.notchLimits?.map(\.id) == ["gpt_primary"])
        #expect(service.notchLimits(sessionsPopup: false)?.map(\.id) == ["gpt_primary", "gpt_secondary"])
        // Claude Code at work too: both, a ring each.
        service.claudeCodeBusy = { true }
        let both = service.notchLimits ?? []
        #expect(both.map(\.id) == ["five_hour", "gpt_primary"])
        #expect(both.first?.account == "Claude")
        #expect(IndicatorItem.usageRings(both) == [75, 72])
        // Pinned on the ChatGPT tab: ChatGPT stays below 70 % while Claude alone is in use.
        service.setChatGPT([UsageLimit(id: "gpt_primary", title: "ChatGPT · 5 hours", utilization: 10, resetsAt: nil)], written: nil)
        #expect(service.notchLimits?.map(\.id) == ["five_hour"])
        service.togglePinned(.chatgpt)
        #expect(service.isPinned(.chatgpt) && !service.isPinned(.claude))
        // Pinned, but idle: it waits for the next session (spec CL-24).
        #expect(service.notchLimits?.map(\.id) == ["five_hour"])
        service.gptActivity = Date()
        #expect(service.notchLimits?.map(\.id) == ["five_hour", "gpt_primary"])
        service.claudeCodeBusy = { false }
        service.gptActivity = Date().addingTimeInterval(-6 * 60)
        #expect(service.notchLimits == nil)
    }
}
