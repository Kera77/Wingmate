import SwiftUI

/// Which Claude account answers in the AI module (spec AI-53): Claude Code's login, or an account added under
/// Settings › General › AI usage accounts.
extension ClaudeChatService {
    static let accountKey = "aiClaudeAccount"

    var claudeAccounts: [ClaudeAccount] { claudeUsage?.accounts ?? [.claudeCode] }

    /// The chosen account; Claude Code's login when none is chosen or the chosen one was removed.
    var claudeAccount: ClaudeAccount {
        get {
            access(keyPath: \.claudeAccount)
            let id = defaults.string(forKey: Self.accountKey) ?? ClaudeAccount.claudeCodeID
            return claudeAccounts.first { $0.id == id } ?? claudeAccounts.first { $0.isClaudeCode } ?? .claudeCode
        }
        set {
            withMutation(keyPath: \.claudeAccount) { defaults.set(newValue.id, forKey: Self.accountKey) }
        }
    }

    /// What Claude Code gets to answer with an added account. A key in the environment would come before the token.
    nonisolated static func environment(_ base: [String: String], accountToken: String?) -> [String: String] {
        guard let accountToken else { return base }
        var environment = base
        environment["ANTHROPIC_API_KEY"] = nil
        environment["ANTHROPIC_AUTH_TOKEN"] = nil
        environment["CLAUDE_CODE_OAUTH_TOKEN"] = accountToken
        return environment
    }

    /// Runs Claude Code with the chosen account.
    func launchClaude(_ program: URL, arguments: [String], folder: URL, chatID: UUID) {
        let account = claudeAccount
        guard !account.isClaudeCode, let claudeUsage else {
            launch(program, arguments: arguments, folder: folder, chatID: chatID, parse: ClaudeStream.event(fromLine:))
            return
        }
        pendingTask = Task {
            let token = await claudeUsage.accountToken(account.id)
            // Stopped meanwhile.
            guard !Task.isCancelled, workingID == chatID else { return }
            guard let token else {
                let problem = "The account “\(account.name)” can't be used now. If it is signed out, sign in again in "
                    + "Settings › General › AI usage accounts, or pick another account in the header."
                finish(chatID, text: problem, sessionID: nil, isError: true)
                return
            }
            launch(program, arguments: arguments, folder: folder, chatID: chatID, accountToken: token, parse: ClaudeStream.event(fromLine:))
        }
    }
}

/// The header's account menu, only with several Claude accounts (spec AI-53); blue while an added one answers.
struct ClaudeAccountMenu: View {
    var service: ClaudeChatService

    var body: some View {
        let chosen = service.claudeAccount
        Menu {
            Picker("Claude account", selection: Binding(
                get: { chosen.id },
                set: { id in service.claudeAccounts.first { $0.id == id }.map { service.claudeAccount = $0 } }
            )) {
                ForEach(service.claudeAccounts) { Text($0.name).tag($0.id) }
            }
            .pickerStyle(.inline)
        } label: {
            Image(systemName: "person.crop.circle")
                .foregroundStyle(chosen.isClaudeCode ? Color.white.level(0.65) : ClaudeUsageView.blue)
        }
        .menuStyle(.button)
        .buttonStyle(.notch)
        .menuIndicator(.hidden)
        .fixedSize()
        .help("Claude account: \(chosen.name)")
        .accessibilityLabel("Claude account")
        .accessibilityIdentifier("ai.account")
    }
}
