import Foundation

/// Claude Code's login as stored in its keychain item, with what renewing it needs (spec CL-1, CL-19).
struct ClaudeCodeLogin: Sendable, Equatable {
    let access: String
    let refresh: String
    let expires: Date?
    /// The scopes Claude Code signed in with; a renewal asks for the same ones.
    let scopes: [String]
    /// The whole item, so a renewal only replaces the token fields.
    let item: Data
}

/// Claude Code's login, read from (and after a renewal written back to) the keychain item it
/// stores (spec CL-1, CL-19).
enum ClaudeCredential: Sendable {
    case token(ClaudeCodeLogin)
    case expired(ClaudeCodeLogin)
    case missing

    static let service = "Claude Code-credentials"

    /// Read with `/usr/bin/security`, the tool Claude Code itself stores the item with, so the
    /// item's access list allows it and macOS does not ask for the password. (Reading it through
    /// the keychain API asked again every time Claude Code renewed its token.)
    nonisolated static func read() -> ClaudeCredential {
        // A long limit: macOS may ask the owner about the keychain item first.
        guard let result = ProcessRunner.run(SecurityTool.path, ["find-generic-password", "-s", service, "-w"], timeout: 120),
              result.succeeded
        else { return .missing }
        let trimmed = String(bytes: result.output, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return parse(Data(trimmed.utf8), now: Date())
    }

    nonisolated static func parse(_ data: Data, now: Date) -> ClaudeCredential {
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let oauth = json["claudeAiOauth"] as? [String: Any],
              let token = oauth["accessToken"] as? String, !token.isEmpty
        else { return .missing }
        let expires = ((oauth["expiresAt"] as? NSNumber)?.doubleValue).map { Date(timeIntervalSince1970: $0 / 1000) }
        let login = ClaudeCodeLogin(
            access: token, refresh: oauth["refreshToken"] as? String ?? "", expires: expires,
            scopes: oauth["scopes"] as? [String] ?? [], item: data
        )
        if let expires, expires <= now { return .expired(login) }
        return .token(login)
    }

    /// The item with the renewed token in place of the old one; every other field stays.
    nonisolated static func renewedItem(_ item: Data, with token: StoredClaudeToken) -> Data? {
        guard var json = try? JSONSerialization.jsonObject(with: item) as? [String: Any],
              var oauth = json["claudeAiOauth"] as? [String: Any]
        else { return nil }
        oauth["accessToken"] = token.access
        if !token.refresh.isEmpty { oauth["refreshToken"] = token.refresh }
        oauth["expiresAt"] = Int64((token.expiresAt.timeIntervalSince1970 * 1000).rounded())
        json["claudeAiOauth"] = oauth
        return try? JSONSerialization.data(withJSONObject: json)
    }

    /// Writes the renewed item back with `/usr/bin/security` (as Claude Code does), keeping the
    /// item's account and access list.
    @discardableResult
    nonisolated static func save(_ item: Data) -> Bool {
        guard let attributes = ProcessRunner.run(SecurityTool.path, ["find-generic-password", "-s", service], timeout: 120),
              attributes.succeeded,
              let account = account(in: String(bytes: attributes.output, encoding: .utf8) ?? "")
        else { return false }
        return SecurityTool.write(item, service: service, account: account)
    }

    /// The account name from `security find-generic-password`'s attribute list (`"acct"<blob>="name"`).
    nonisolated static func account(in attributes: String) -> String? {
        for line in attributes.split(separator: "\n") {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            guard trimmed.hasPrefix("\"acct\"<blob>=\""), trimmed.hasSuffix("\"") else { continue }
            let name = String(trimmed.dropFirst("\"acct\"<blob>=\"".count).dropLast())
            // Quotes or backslashes would break the command line; Claude Code uses the login name.
            return name.isEmpty || name.contains("\"") || name.contains("\\") ? nil : name
        }
        return nil
    }
}

/// Keychain items kept through `/usr/bin/security`. macOS ties an item an app makes itself to that very
/// build when the app is self-signed, and asks for the password after every update; the tool stays the same.
enum SecurityTool {
    static let path = "/usr/bin/security"

    /// Adds or replaces the item. The data goes in as hex on stdin, not in the arguments.
    nonisolated static func write(_ data: Data, service: String, account: String) -> Bool {
        let hex = data.map { String(format: "%02x", $0) }.joined()
        let command = "add-generic-password -U -a \"\(account)\" -s \"\(service)\" -X \(hex)\n"
        // `security -i` reads lines of up to 4 KB; a longer item (MCP sign-ins) goes in the arguments.
        let result = command.utf8.count < 4000
            ? ProcessRunner.run(path, ["-i"], timeout: 120, input: Data(command.utf8))
            : ProcessRunner.run(path, ["add-generic-password", "-U", "-a", account, "-s", service, "-X", hex], timeout: 120)
        guard let result else { return false }
        return result.succeeded && result.errorText.isEmpty
    }
}

extension ClaudeUsageService {
    /// The cached login; read from the keychain only when there is none, or it expired or was refused.
    func credential() async -> ClaudeCredential {
        if let cached = cachedLogin, cached.access != rejectedAccess, cached.expires.map({ $0 > Date() }) ?? true {
            return .token(cached)
        }
        let credential = await Task.detached { ClaudeCredential.read() }.value
        guard case .token(let login) = credential else { return credential }
        // Still the refused token: Claude Code has not renewed it meanwhile.
        if login.access == rejectedAccess { return .expired(login) }
        cachedLogin = login
        return credential
    }

    /// Renews Claude Code's expired or refused login with its refresh token and writes it back to
    /// Claude Code's keychain item, so Claude Code goes on with it too (spec CL-19). Nil, with the
    /// state set, when it could not.
    func renewClaudeCode(_ login: ClaudeCodeLogin) async -> String? {
        let id = ClaudeAccount.claudeCodeID
        // The refresh token rotates: only the installed Wingmate renews it (spec CL-55).
        guard !AppInfo.isDevBuild else {
            usage[id, default: AccountUsage()].state = .failed(Self.devWaitMessage)
            return nil
        }
        guard !login.refresh.isEmpty else {
            DiagnosticsLog.write("claude-usage", "Claude Code login has no refresh token")
            usage[id, default: AccountUsage()].state = .signedOut
            return nil
        }
        let old = StoredClaudeToken(access: login.access, refresh: login.refresh, expiresAt: login.expires ?? .distantPast)
        let renewed: StoredClaudeToken
        do {
            guard let value = try await ClaudeOAuth.refresh(old, scope: login.scopes.isEmpty ? nil : login.scopes.joined(separator: " "))
            else {
                DiagnosticsLog.write("claude-usage", "Claude Code login renewal refused")
                usage[id, default: AccountUsage()].state = .signedOut
                return nil
            }
            renewed = value
        } catch {
            // A network error: try again at the next refresh.
            usage[id, default: AccountUsage()].state = .failed(error.localizedDescription)
            return nil
        }
        let item = ClaudeCredential.renewedItem(login.item, with: renewed)
        let saved = await Task.detached { item.map { ClaudeCredential.save($0) } ?? false }.value
        DiagnosticsLog.write("claude-usage", "Claude Code login renewed, saved to its keychain item: \(saved)")
        rejectedAccess = nil
        cachedLogin = ClaudeCodeLogin(
            access: renewed.access, refresh: renewed.refresh.isEmpty ? login.refresh : renewed.refresh,
            expires: renewed.expiresAt, scopes: login.scopes, item: item ?? login.item
        )
        return renewed.access
    }
}
