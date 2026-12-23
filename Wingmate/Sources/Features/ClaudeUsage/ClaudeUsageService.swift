import AppKit
import Observation

/// Polls the Claude subscription usage with Claude Code's login and the accounts added in
/// Settings (spec CL-1…CL-15).
@MainActor
@Observable
final class ClaudeUsageService {
    enum State: Equatable, Sendable {
        case idle
        case loading
        case loaded
        /// No Claude Code login in the keychain (or access was refused).
        case noCredentials
        /// The sign-in ended: renewing it was refused (spec CL-9, CL-19).
        case signedOut
        case failed(String)
    }

    /// Claude Code's login first, then the accounts added in Settings (spec CL-8).
    var accounts: [ClaudeAccount] = [.claudeCode]
    var usage: [String: AccountUsage] = [:]
    /// The account whose session grew last (spec CL-10).
    var activeID = ClaudeAccount.claudeCodeID
    /// The account picked by hand; nil is Auto (spec CL-11).
    var selection: String? {
        didSet { settings.defaults.set(selection, forKey: Self.selectionKey) }
    }
    /// A sign-in in progress or its error, for Settings.
    var signInMessage: String?
    var isSigningIn = false

    /// ChatGPT's limits, from Codex's logs (spec AI-6).
    var gptLimits: [UsageLimit] = []
    private(set) var gptUpdated: Date?
    /// Gemini's limits, from `agy usage` (spec AI-49).
    var gemLimits: [UsageLimit] = []
    var gemUpdated: Date?
    /// When agy last wrote a conversation: Gemini is in use (spec AI-49).
    var gemActivity: Date?
    /// "limit key|10 % step" of the fullest limit when its notch indicator was hidden (spec CL-6).
    var dismissedIndicator: String? {
        didSet { settings.defaults.set(dismissedIndicator, forKey: Self.dismissedKey) }
    }

    let settings: AppSettings
    let notify: (String, String) -> Void
    @ObservationIgnored private var timer: Poller?
    @ObservationIgnored private var settingsObserver: ChangeObservation?
    @ObservationIgnored private var isRefreshing = false
    /// Claude Code's login read from its keychain item (spec CL-1).
    @ObservationIgnored var cachedLogin: ClaudeCodeLogin?
    /// An access token the server refused although it had not expired: renewed next (spec CL-19).
    @ObservationIgnored var rejectedAccess: String?
    /// Tokens of the added accounts, read from Wingmate's keychain item once.
    @ObservationIgnored var storedTokens: [String: StoredClaudeToken] = [:]
    /// Token reads under way: a refresh token works only once, so the chat and the poll share one (spec AI-53).
    @ObservationIgnored var tokenReads: [String: Task<String?, Never>] = [:]

    private static let refreshInterval: TimeInterval = 5 * 60
    private static let minimumInterval: TimeInterval = 60
    /// A session that grew within this time counts as being used (spec CL-12).
    static let consumingWindow: TimeInterval = 12 * 60
    static let alertStateKey = "claudeUsageAlertState"
    private static let dismissedKey = "claudeIndicatorDismissed"
    static let accountsKey = "claudeUsageAccounts"
    static let devWaitMessage = "Waiting for the installed Wingmate to renew the sign-in."
    private static let selectionKey = "claudeUsageAccount"
    private static let endpoint = URL(string: "https://api.anthropic.com/api/oauth/usage")

    init(settings: AppSettings, notify: @escaping (String, String) -> Void) {
        self.settings = settings
        self.notify = notify
        dismissedIndicator = settings.defaults.string(forKey: Self.dismissedKey)
        gptSessionPinned = settings.defaults.bool(forKey: Self.gptPinnedKey)
        gemSessionPinned = settings.defaults.bool(forKey: Self.gemPinnedKey)
        let saved = settings.defaults.data(forKey: Self.accountsKey)
            .flatMap { try? JSONDecoder().decode([ClaudeAccount].self, from: $0) } ?? []
        let claudeCode = saved.first(where: \.isClaudeCode) ?? .claudeCode
        let merged = Self.mergedCopies(saved.filter { !$0.isClaudeCode })
        accounts = [claudeCode] + merged.kept
        if !merged.removed.isEmpty {
            settings.defaults.set(try? JSONEncoder().encode(accounts), forKey: Self.accountsKey)
            merged.removed.forEach { settings.defaults.removeObject(forKey: Self.alertStateKey + "." + $0) }
            Task.detached { merged.removed.forEach(ClaudeAccountKeychain.delete) }
        }
        selection = settings.defaults.string(forKey: Self.selectionKey).flatMap { id in
            accounts.contains { $0.id == id } ? id : nil
        }
    }

    // MARK: - The shown account

    var hasSeveralAccounts: Bool { accounts.count > 1 }

    /// The picked account, otherwise the one in use (spec CL-10, CL-11).
    var shownID: String { selection ?? activeID }

    var shownAccount: ClaudeAccount { accounts.first { $0.id == shownID } ?? accounts[0] }

    private var shown: AccountUsage { usage[shownID] ?? AccountUsage() }

    var state: State { shown.state }
    var limits: [UsageLimit] { shown.limits }
    var lastUpdated: Date? { shown.lastUpdated }

    /// Its session grew within the last refreshes (spec CL-12).
    func isConsuming(_ id: String, now: Date = Date()) -> Bool {
        usage[id]?.lastGrowth.map { now.timeIntervalSince($0) < Self.consumingWindow } ?? false
    }

    func select(_ id: String?) {
        selection = id.flatMap { id in accounts.contains { $0.id == id } ? id : nil }
    }

    /// The fullest limit.
    var peak: UsageLimit? {
        limits.max { $0.utilization < $1.utilization }
    }

    /// The session (5 hour) limit.
    var session: UsageLimit? { shown.session }

    /// Every account's session, named when there are several (spec CL-13).
    var sessions: [UsageLimit] {
        accounts.compactMap { account in
            guard let entry = usage[account.id], entry.state == .loaded, var session = entry.session else { return nil }
            if hasSeveralAccounts {
                session = UsageLimit(
                    id: account.id + "|" + session.id, title: session.title, utilization: session.utilization,
                    resetsAt: session.resetsAt, account: account.name
                )
            }
            return session
        }
    }

    /// ChatGPT's session pinned beside the notch, separately from Claude's (spec CL-20).
    var gptSessionPinned = false {
        didSet { settings.defaults.set(gptSessionPinned, forKey: Self.gptPinnedKey) }
    }
    static let gptPinnedKey = "gptSessionPinned"
    /// Gemini's weekly limit pinned beside the notch (spec AI-49).
    var gemSessionPinned = false {
        didSet { settings.defaults.set(gemSessionPinned, forKey: Self.gemPinnedKey) }
    }
    static let gemPinnedKey = "gemSessionPinned"
    /// A Claude Code session is working or waiting; nil while unknown (set by the app, spec CL-20, CL-24).
    @ObservationIgnored var claudeCodeBusy: () -> Bool? = { nil }
    /// When a Claude Code session was last seen at work (spec CL-61).
    @ObservationIgnored var lastCodeUse = Date.distantPast
    /// What the ring showed at the last look; a change redraws the notch (spec CL-24).
    var ringState = RingState()
    @ObservationIgnored var ringPollers: [Poller] = []
    /// The AIs whose ring shows a deploy (spec CL-23).
    @ObservationIgnored var deployingAIs: () -> Set<AIProvider> = { [] }
    /// When Codex last wrote its log: ChatGPT is in use (spec CL-20).
    var gptActivity: Date?

    /// The limit shown by the menu bar ring: the session, otherwise the fullest one.
    var primary: UsageLimit? {
        limits.first { $0.title.hasPrefix("Session") } ?? limits.max { $0.utilization < $1.utilization }
    }

    var summary: String {
        let text = limits.map { "\($0.title) \(Int($0.utilization.rounded()))%" }.joined(separator: " · ")
        return hasSeveralAccounts && !text.isEmpty ? shownAccount.name + " · " + text : text
    }

    // MARK: - Polling

    func start() {
        settingsObserver = observeChanges { [settings] in _ = settings.isEnabled(.claudeUsage) } onChange: { [weak self] in
            self?.applyEnabled()
        }
        applyEnabled()
    }

    private func applyEnabled() {
        let enabled = settings.isEnabled(.claudeUsage)
        if enabled, timer == nil {
            let settings = settings
            self.timer = Poller.start(
                every: Self.refreshInterval, isActive: { settings.isEnabled(.claudeUsage) }, action: { [weak self] in self?.refresh() }
            )
            refresh()
        } else if !enabled, let timer {
            timer.invalidate()
            self.timer = nil
        }
    }

    /// Refreshes unless it did within the last minute (opening the view calls this).
    func refreshIfStale() {
        guard let lastUpdated, Date().timeIntervalSince(lastUpdated) < Self.minimumInterval else {
            refresh()
            return
        }
    }

    func refresh() {
        refreshChatGPT()
        guard !isRefreshing, let endpoint = Self.endpoint else { return }
        isRefreshing = true
        for account in accounts where usage[account.id]?.limits.isEmpty ?? true {
            usage[account.id, default: AccountUsage()].state = .loading
        }
        let ids = accounts.map(\.id)
        Task {
            defer { isRefreshing = false }
            for id in ids {
                await refresh(id, endpoint: endpoint)
            }
        }
    }

    private func refresh(_ id: String, endpoint: URL, retry: Bool = true) async {
        let token: String
        if id == ClaudeAccount.claudeCodeID {
            switch await credential() {
            case .missing:
                usage[id, default: AccountUsage()].state = .noCredentials
                return
            case .expired(let login):
                // Renewed with Claude Code's refresh token and written back (spec CL-19).
                guard let value = await renewClaudeCode(login) else { return }
                token = value
            case .token(let login):
                token = login.access
            }
        } else {
            guard let value = await accountToken(id) else {
                usage[id, default: AccountUsage()].state = .signedOut
                return
            }
            token = value
        }
        do {
            let (data, status) = try await Self.fetch(endpoint, token: token)
            if retry, id == ClaudeAccount.claudeCodeID, status == 401 {
                // Refused before its expiry: renew it once right away (spec CL-19).
                rejectedAccess = token
                cachedLogin = nil
                await refresh(id, endpoint: endpoint, retry: false)
                return
            }
            try handle(data: data, status: status, for: id)
            if status == 200 { await ClaudeModels.refreshIfDue(token: token) }
        } catch {
            usage[id, default: AccountUsage()].state = .failed(error.localizedDescription)
        }
    }

    /// ChatGPT's limits from the newest Codex log (spec AI-6).
    func refreshChatGPT() {
        Task { [weak self] in
            let (found, written) = await Task.detached { (CodexUsage.read(), CodexUsage.lastWritten()) }.value
            if self?.gptLimits != found { self?.gptLimits = found }
            if self?.gptActivity != written { self?.gptActivity = written }
            self?.gptUpdated = Date()
        }
    }

    private func handle(data: Data, status: Int, for id: String) throws {
        let shape = ClaudeUsageParser.labels(of: data) + "\n" + ClaudeUsageParser.structure(of: data)
        let source = id == ClaudeAccount.claudeCodeID ? "Claude Code" : "added account"
        DiagnosticsLog.write("claude-usage", "HTTP \(status) (\(source))\n" + shape)
        switch status {
        case 200:
            apply(try ClaudeUsageParser.limits(from: data), for: id)
        case 401, 403:
            // Claude Code may have renewed the token meanwhile: read it again next time.
            if id == ClaudeAccount.claudeCodeID { cachedLogin = nil } else { storedTokens[id] = nil }
            usage[id, default: AccountUsage()].state = .signedOut
        default:
            usage[id, default: AccountUsage()].state = .failed("HTTP \(status)")
        }
    }

    func apply(_ limits: [UsageLimit], for id: String, now: Date = Date()) {
        var entry = usage[id] ?? AccountUsage()
        let before = entry.session.map { $0.precise ?? $0.utilization }
        let lastRead = entry.lastUpdated ?? .distantPast
        noteCodeUse(now: now)
        entry.limits = limits
        entry.lastUpdated = now
        entry.state = .loaded
        // Its session grew: this account is being used (spec CL-10).
        if let before, let after = entry.session.map({ $0.precise ?? $0.utilization }), after > before {
            entry.lastGrowth = now
            if lastCodeUse < lastRead { entry.chatGrowth = now }
            activeID = id
        }
        usage[id] = entry
        alert(limits, for: id, now: now)
    }

    nonisolated private static func fetch(_ url: URL, token: String) async throws -> (Data, Int) {
        var request = URLRequest(url: url)
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        request.setValue("oauth-2025-04-20", forHTTPHeaderField: "anthropic-beta")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue("Wingmate", forHTTPHeaderField: "User-Agent")
        request.timeoutInterval = 20
        let (data, response) = try await URLSession.shared.data(for: request)
        return (data, (response as? HTTPURLResponse)?.statusCode ?? 0)
    }
}
