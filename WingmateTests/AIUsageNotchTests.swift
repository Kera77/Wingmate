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
        // Beside a Claude session Claude's ring goes last, next to it (spec CL-31).
        #expect(IndicatorItem.pillRings(both, claudeLast: true) == [72, 75])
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

    /// Spec CL-61: a chat (usage growing without Claude Code) shows the ring; Claude Code's own growth does not hold it.
    @Test @MainActor func chatShowsTheRing() {
        let defaults = UserDefaults(suiteName: "WingmateTests-\(UUID().uuidString)") ?? .standard
        let service = ClaudeUsageService(settings: AppSettings(defaults: defaults)) { _, _ in }
        let id = ClaudeAccount.claudeCodeID
        func read(_ precise: Double, at now: Date) {
            let limit = UsageLimit(id: "session", title: "Session (5 hr)", utilization: 20, resetsAt: nil, precise: precise)
            service.apply([limit], for: id, now: now)
        }
        service.togglePinned(.claude)
        let start = Date()
        service.claudeCodeBusy = { true }
        read(20.1, at: start)
        read(20.2, at: start.addingTimeInterval(300))
        // Claude Code stopped since the last reading: the growth may still be its own.
        service.claudeCodeBusy = { false }
        read(20.3, at: start.addingTimeInterval(600))
        #expect(!service.isActive(.claude, now: start.addingTimeInterval(600)))
        // Growing on without it: a chat, though the whole percent stayed the same.
        read(20.4, at: start.addingTimeInterval(900))
        #expect(service.isActive(.claude, now: start.addingTimeInterval(900)))
        #expect(service.shownAIs(now: start.addingTimeInterval(900)) == [.claude])
        read(20.4, at: start.addingTimeInterval(1200))
        #expect(!service.isActive(.claude, now: start.addingTimeInterval(900 + 12 * 60)))
    }

    /// Spec AI-49, AI-50: Gemini's weekly bucket from `agy usage --json` is its session, a third ring.
    @Test @MainActor func geminiWeeklyStandsAsItsRing() throws {
        let json = #"{"command":{"name":"usage","data":{"groups":[{"name":"Gemini Models","buckets":[{"id":"gemini-weekly","#
            + #""window":"weekly","remaining_fraction":0.25,"reset_time":"2026-12-13T19:19:53Z"}]}]}}}"#
        let limits = GeminiUsage.limits(from: Data(json.utf8))
        let limit = try #require(limits.first)
        #expect(limit.id == "gem_gemini-weekly" && limit.title == "Gemini · 7 days" && limit.utilization == 75)
        #expect(limit.provider == .gemini && !limit.isWeekly && limit.resetsAt != nil)
        #expect(GeminiUsage.limits(from: Data("{}".utf8)).isEmpty)

        let defaults = UserDefaults(suiteName: "WingmateTests-\(UUID().uuidString)") ?? .standard
        let service = ClaudeUsageService(settings: AppSettings(defaults: defaults)) { _, _ in }
        service.gemLimits = limits
        #expect(service.notchLimits == nil)
        service.gemActivity = Date()
        #expect(service.notchLimits?.map(\.id) == ["gem_gemini-weekly"])
        #expect(IndicatorItem.usageRingProviders(service.notchLimits ?? []) == [.gemini])
        service.togglePinned(.gemini)
        #expect(service.isPinned(.gemini) && !service.isPinned(.chatgpt))

        let now = Date()
        #expect(AISessionLogs.geminiAtWork(lastWritten: now.addingTimeInterval(-20), now: now))
        #expect(!AISessionLogs.geminiAtWork(lastWritten: now.addingTimeInterval(-120), now: now))
        #expect(!AISessionLogs.geminiAtWork(lastWritten: nil, now: now))
    }
}
