import AppKit

/// Added accounts, their tokens and per-account alerts (spec CL-8, CL-9, CL-14).
extension ClaudeUsageService {
    /// An added account's token, renewed by Wingmate shortly before it expires (spec CL-8, CL-9).
    func accountToken(_ id: String) async -> String? {
        if let running = tokenReads[id] { return await running.value }
        let read = Task { await readAccountToken(id) }
        tokenReads[id] = read
        defer { tokenReads[id] = nil }
        return await read.value
    }

    private func readAccountToken(_ id: String) async -> String? {
        if storedTokens[id] == nil {
            storedTokens[id] = await Task.detached { ClaudeAccountKeychain.read(id) }.value
        }
        guard var token = storedTokens[id] else { return nil }
        if AppInfo.isDevBuild, token.expiresAt.timeIntervalSinceNow <= 5 * 60 {
            // Only the installed Wingmate renews; take what it wrote back (spec CL-55).
            token = await Task.detached { ClaudeAccountKeychain.read(id) }.value ?? token
            storedTokens[id] = token
            return token.expiresAt > Date() ? token.access : nil
        }
        if token.expiresAt.timeIntervalSinceNow > 5 * 60 { return token.access }
        let renewed: StoredClaudeToken
        do {
            guard let value = try await ClaudeOAuth.refresh(token) else {
                // Revoked: "Signed out" until the owner signs in again (spec CL-9).
                storedTokens[id] = nil
                return nil
            }
            renewed = value
        } catch {
            // A network error: try again at the next refresh.
            return nil
        }
        storedTokens[id] = renewed
        await Task.detached { ClaudeAccountKeychain.write(renewed, for: id) }.value
        return renewed.access
    }

    /// Alerts counted per account, named when there are several (spec CL-5, CL-5b, CL-14).
    func alert(_ limits: [UsageLimit], for id: String, now: Date) {
        let key = id == ClaudeAccount.claudeCodeID ? Self.alertStateKey : Self.alertStateKey + "." + id
        let stored = (settings.defaults.data(forKey: key))
            .flatMap { try? JSONDecoder().decode([String: UsageAlertState].self, from: $0) } ?? [:]
        let result = UsageAlerts.evaluate(limits, state: stored, now: now)
        if let data = try? JSONEncoder().encode(result.state) {
            settings.defaults.set(data, forKey: key)
        }
        guard settings.claudeUsageAlerts else { return }
        let prefix = hasSeveralAccounts ? (accounts.first { $0.id == id }?.name ?? "") + " · " : ""

        // The session started over (spec CL-5b).
        for limit in result.reset where limit.title.hasPrefix("Session") {
            notify("AI session reset", "\(prefix)\(limit.title) is at \(Int(limit.utilization.rounded()))% again.")
        }
        // Only when a new 10 % step is reached, never again for the same step (spec CL-5).
        for limit in result.due {
            let reset = limit.resetsAt.map { "Resets " + UsageAlerts.resetText($0, now: now) } ?? ""
            let message = limit.utilization >= 100 ? "Limit reached." : "You are close to the limit."
            notify("AI usage: \(prefix)\(limit.title) \(Int(limit.utilization.rounded()))%", "\(message) \(reset)")
        }
    }

    // MARK: - Accounts (spec CL-8)

    /// Signs in to claude.ai in the browser and adds the account, or renews `id`'s sign-in.
    func signIn(replacing id: String? = nil) {
        guard !isSigningIn else { return }
        isSigningIn = true
        signInMessage = "Finish signing in in your browser…"
        Task {
            defer { isSigningIn = false }
            do {
                let result = try await ClaudeOAuth.signIn { NSWorkspace.shared.open($0) }
                // The same account signed in again replaces its sign-in (spec CL-54).
                let accountID = id ?? accounts.first { !$0.isClaudeCode && $0.name == result.suggestedName }?.id
                    ?? UUID().uuidString
                guard await Task.detached(operation: { ClaudeAccountKeychain.write(result.token, for: accountID) }).value else {
                    signInMessage = "Couldn't save the sign-in in the keychain."
                    return
                }
                storedTokens[accountID] = result.token
                if !accounts.contains(where: { $0.id == accountID }) {
                    accounts.append(ClaudeAccount(id: accountID, name: uniqueName(result.suggestedName)))
                    saveAccounts()
                }
                signInMessage = nil
                refresh()
            } catch is CancellationError {
                signInMessage = nil
            } catch {
                signInMessage = "Sign-in failed: \(error.localizedDescription)"
            }
        }
    }

    func rename(_ id: String, to name: String) {
        guard let index = accounts.firstIndex(where: { $0.id == id }) else { return }
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        accounts[index].name = trimmed.isEmpty ? (accounts[index].isClaudeCode ? "Claude Code" : "Account") : trimmed
        saveAccounts()
    }

    /// Removes an added account and its token; Claude Code's login stays.
    func remove(_ id: String) {
        guard id != ClaudeAccount.claudeCodeID else { return }
        accounts.removeAll { $0.id == id }
        usage[id] = nil
        storedTokens[id] = nil
        if selection == id { selection = nil }
        if activeID == id { activeID = ClaudeAccount.claudeCodeID }
        settings.defaults.removeObject(forKey: Self.alertStateKey + "." + id)
        saveAccounts()
        Task.detached { ClaudeAccountKeychain.delete(id) }
    }

    func uniqueName(_ name: String) -> String {
        var candidate = name
        var number = 2
        while accounts.contains(where: { $0.name == candidate }) {
            candidate = "\(name) \(number)"
            number += 1
        }
        return candidate
    }

    /// Merges "name 2", "name 3"… copies of an added account into the newest, named "name" (spec CL-54).
    /// shortcut: matched by name only, upgrade to the account's id if two real accounts ever share a name.
    static func mergedCopies(_ list: [ClaudeAccount]) -> (kept: [ClaudeAccount], removed: [String]) {
        func base(_ name: String) -> String {
            let parts = name.split(separator: " ")
            guard parts.count > 1, let last = parts.last, Int(last).map({ $0 >= 2 }) == true else { return name }
            let stem = parts.dropLast().joined(separator: " ")
            return list.contains { !$0.isClaudeCode && $0.name == stem } ? stem : name
        }
        var kept: [ClaudeAccount] = []
        var removed: [String] = []
        for account in list {
            guard !account.isClaudeCode, let index = kept.firstIndex(where: { !$0.isClaudeCode && base($0.name) == base(account.name) })
            else { kept.append(account); continue }
            removed.append(kept[index].id)
            kept[index] = ClaudeAccount(id: account.id, name: base(account.name))
        }
        return (kept, removed)
    }

    func saveAccounts() {
        if let data = try? JSONEncoder().encode(accounts) {
            settings.defaults.set(data, forKey: Self.accountsKey)
        }
    }

    // MARK: - Tests

    /// Puts the service into a loaded state without the keychain or the network (tests, previews).
    func setLoadedState(_ limits: [UsageLimit], updated: Date = Date()) {
        usage[shownID] = AccountUsage(state: .loaded, limits: limits, lastUpdated: updated)
    }

    /// ChatGPT's limits and Codex's last log write without reading the logs (tests).
    func setChatGPT(_ limits: [UsageLimit], written: Date?) {
        gptLimits = limits
        gptActivity = written
    }

    /// Adds an account and its usage without signing in (tests).
    func setLoadedState(_ limits: [UsageLimit], account: ClaudeAccount, previous: [UsageLimit]? = nil) {
        if !accounts.contains(where: { $0.id == account.id }) { accounts.append(account) }
        if let previous { usage[account.id] = AccountUsage(state: .loaded, limits: previous, lastUpdated: Date()) }
        apply(limits, for: account.id)
    }
}
