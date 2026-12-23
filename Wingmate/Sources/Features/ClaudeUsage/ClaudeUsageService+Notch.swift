import Foundation

/// Which AI's usage stands beside the notch: the one in use, or the ones pinned (spec CL-20).
extension ClaudeUsageService {
    /// Claude becomes the AI in use while a Claude Code session works (spec CL-20).
    func start(following sessions: ClaudeSessionService) {
        claudeCodeBusy = { sessions.isBusy() }
        deployingAIs = { sessions.deployingAIs() }
        KeepAwake.shared.follow(sessions) // Until session ends (spec KA-17).
        start()
        // Nothing else redraws the notch when a deploy's minute or the idle time is over (spec CL-24).
        let isOn = { [settings] in settings.isEnabled(.claudeUsage) }
        ringPollers = [
            Poller.start(every: 10, isActive: isOn) { [weak self] in self?.checkRing() },
            Poller.start(every: 60, isActive: isOn) { [weak self] in
                self?.checkCodex()
                self?.checkGemini()
            }
        ]
    }

    /// The AIs beside the notch and the deploys on their rings (spec CL-24).
    struct RingState: Equatable {
        var shown: [AIProvider] = []
        var deploying: Set<AIProvider> = []
    }

    func noteCodeUse(now: Date = Date()) {
        if claudeCodeBusy() == true { lastCodeUse = now }
    }

    func checkRing() {
        noteCodeUse()
        let next = RingState(shown: shownAIs(), deploying: deployingAIs())
        if next != ringState { ringState = next }
    }

    /// Whether Codex is at work, more often than its limits are read.
    private func checkCodex() {
        guard !gptLimits.isEmpty else { return }
        Task { [weak self] in
            let written = await Task.detached(priority: .utility) { CodexUsage.lastWritten() }.value
            if let self, self.gptActivity != written { self.gptActivity = written }
        }
    }

    /// Whether agy is at work; its limits are read again at most every five minutes while it is (spec AI-49).
    private func checkGemini() {
        Task { [weak self] in
            let written = await Task.detached(priority: .utility) { GeminiUsage.lastWritten() }.value
            guard let self else { return }
            if gemActivity != written { gemActivity = written }
            let stale = gemUpdated.map { Date().timeIntervalSince($0) > 5 * 60 } ?? true
            if isActive(.gemini), stale { refreshGemini() }
        }
    }

    /// Gemini's limits from agy (spec AI-49).
    func refreshGemini() {
        gemUpdated = Date()
        Task { [weak self] in
            let (found, written) = await Task.detached { (GeminiUsage.read(), GeminiUsage.lastWritten()) }.value
            if self?.gemLimits != found, !found.isEmpty { self?.gemLimits = found }
            if self?.gemActivity != written { self?.gemActivity = written }
        }
    }

    /// Reads the AI's limits again (spec AI-6, AI-49).
    func refresh(_ provider: AIProvider) {
        switch provider {
        case .chatgpt: refreshChatGPT()
        case .gemini: refreshGemini()
        default: refresh()
        }
    }

    /// Claude's session nearest its limit (spec CL-13).
    var claudeNearest: UsageLimit? { sessions.max { $0.utilization < $1.utilization } }

    /// ChatGPT's five-hour window, never its weekly one (spec CL-20).
    var gptSession: UsageLimit? {
        gptLimits.filter { !$0.isWeekly }.max { $0.utilization < $1.utilization }
    }

    func session(of provider: AIProvider) -> UsageLimit? {
        switch provider {
        case .claude: claudeNearest
        case .chatgpt: gptSession
        // Gemini has only a weekly window: it stands as its session (spec AI-49).
        case .gemini: gemLimits.max { $0.utilization < $1.utilization }
        case .apple: nil
        }
    }

    /// The AI in use: a Claude Code session at work or a chat in the Claude app or on claude.ai (Claude's
    /// usage growing without a session, spec CL-61), Codex writing its log (spec CL-20, CL-24).
    func isActive(_ provider: AIProvider, now: Date = Date()) -> Bool {
        switch provider {
        case .claude: claudeCodeBusy() == true || accounts.contains { isChatting($0.id, now: now) }
        case .chatgpt: gptActivity.map { now.timeIntervalSince($0) < ClaudeSessionService.idleAfter } ?? false
        case .gemini: gemActivity.map { now.timeIntervalSince($0) < ClaudeSessionService.idleAfter } ?? false
        case .apple: false
        }
    }

    /// A chat used this account within the last refreshes (spec CL-61).
    private func isChatting(_ id: String, now: Date) -> Bool {
        usage[id]?.chatGrowth.map { now.timeIntervalSince($0) < Self.consumingWindow } ?? false
    }

    func isPinned(_ provider: AIProvider) -> Bool {
        switch provider {
        case .claude: settings.claudeSessionPinned
        case .gemini: gemSessionPinned
        default: gptSessionPinned
        }
    }

    /// The AIs beside the notch (spec CL-20): one with a deploy (CL-23) always; otherwise only an AI
    /// in use (CL-24), pinned or from 70 % and not after its X.
    func shownAIs(now: Date = Date()) -> [AIProvider] {
        let deploying = deployingAIs()
        return AIProvider.metered.filter { provider in
            guard let session = session(of: provider) else { return false }
            if deploying.contains(provider) { return true }
            guard isActive(provider, now: now) else { return false }
            return isPinned(provider) || session.utilization >= UsageAlerts.threshold && !isDismissed(session)
        }
    }

    func isDismissed(_ limit: UsageLimit) -> Bool {
        (dismissedIndicator ?? "").split(separator: "\n").contains { UsageAlerts.isDismissed(limit, marker: String($0)) }
    }

    /// What the notch shows (spec CL-6, CL-20): each shown AI's session, a ring each. With several
    /// accounts the hover lists every running Claude session by name (spec CL-13); with both AIs
    /// Claude's is named too.
    var notchLimits: [UsageLimit]? {
        guard settings.isEnabled(.claudeUsage), settings.claudeRingVisible else { return nil }
        _ = ringState // Redrawn when it changes (spec CL-24).
        let shown = shownAIs()
        guard !shown.isEmpty else { return nil }
        return shown.flatMap { sessionLimits(of: $0, named: shown.count > 1) }
    }

    func sessionLimits(of provider: AIProvider, named: Bool) -> [UsageLimit] {
        guard provider == .claude else { return session(of: provider).map { [$0] } ?? [] }
        guard let nearest = claudeNearest else { return [] }
        guard hasSeveralAccounts else { return [named ? Self.named(nearest, "Claude") : nearest] }
        let others = sessions.filter { $0.id != nearest.id && $0.utilization > 0 }
            .sorted { $0.utilization > $1.utilization }
        return [nearest] + others
    }

    static func named(_ limit: UsageLimit, _ name: String) -> UsageLimit {
        UsageLimit(id: limit.id, title: limit.title, utilization: limit.utilization, resetsAt: limit.resetsAt, account: name)
    }

    /// While Claude Code sessions dropped the usage down (spec CS-7) Claude's ring shows below 70 %
    /// and after its X too; without usage data it shows empty, for the sessions.
    /// The shown AIs' weekly limits come after them, for the hover only (spec CL-16, CL-20).
    func notchLimits(sessionsPopup: Bool) -> [UsageLimit]? {
        if let limits = notchLimits { return limits + weeklies(for: Set(limits.map(\.provider))) }
        guard sessionsPopup, settings.isEnabled(.claudeUsage), settings.claudeRingVisible else { return nil }
        return (claudeNearest.map { [$0] } ?? []) + weeklies(for: [.claude])
    }

    /// Every account's weekly (7 day) limit, named when there are several, and ChatGPT's
    /// weekly window (spec CL-16, CL-20).
    func weeklies(for shown: Set<AIProvider>) -> [UsageLimit] {
        var result: [UsageLimit] = []
        if shown.contains(.claude) {
            result += accounts.compactMap { account in
                guard let entry = usage[account.id], entry.state == .loaded,
                      var weekly = entry.limits.first(where: { $0.id == "seven_day" || $0.title.hasPrefix("Weekly") })
                else { return nil }
                if hasSeveralAccounts {
                    weekly = UsageLimit(
                        id: account.id + "|" + weekly.id, title: weekly.title, utilization: weekly.utilization,
                        resetsAt: weekly.resetsAt, account: account.name
                    )
                } else if shown.count > 1 {
                    weekly = Self.named(weekly, "Claude")
                }
                return weekly
            }
        }
        if shown.contains(.chatgpt), let weekly = gptLimits.first(where: \.isWeekly) { result.append(weekly) }
        return result
    }

    /// Any AI pinned beside the notch (spec CL-6b, CL-20).
    var isSessionPinned: Bool { AIProvider.metered.contains(where: isPinned) }

    /// Pins or unpins the AI whose tab is open in the AI Usage view (spec CL-20).
    func togglePinned(_ provider: AIProvider) {
        switch provider {
        case .claude: settings.claudeSessionPinned.toggle()
        case .gemini: gemSessionPinned.toggle()
        default: gptSessionPinned.toggle()
        }
    }

    /// Hides the notch indicator until each shown session reaches its next 10 % (or resets),
    /// and unpins them (spec CL-6, CL-20).
    func dismissIndicator() {
        let shown = shownAIs()
        settings.claudeSessionPinned = false
        gptSessionPinned = false
        gemSessionPinned = false
        let markers = shown.compactMap { session(of: $0) }.map(UsageAlerts.dismissMarker(for:))
        guard !markers.isEmpty else { return }
        dismissedIndicator = markers.joined(separator: "\n")
    }
}
