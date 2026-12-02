import Foundation

/// The Wings' words for the Sessions tab.
enum ClaudeSessionsWing {
    static func left(_ sessions: [ClaudeSession], now: Date = Date()) -> String {
        sessions.first.map { session in
            if let deploy = session.deploy, deploy.phase(now: now) == .deploying {
                return "\(session.project) · Deploying \(deploy.step)/\(DeployProgress.stepNames.count)"
            }
            return "\(session.project) · \(session.deployPhase?.title ?? session.state.title)"
        } ?? "Claude Code"
    }

    static func right(_ sessions: [ClaudeSession]) -> String {
        let working = sessions.filter { $0.state == .working }.count
        let waiting = sessions.filter { [.asks, .needsYou].contains($0.state) }.count
        if sessions.isEmpty { return "No sessions" }
        return [working > 0 ? "\(working) working" : nil, waiting > 0 ? "\(waiting) waiting" : nil]
            .compactMap { $0 }.joined(separator: " · ").nonEmpty ?? "\(sessions.count) session\(sessions.count == 1 ? "" : "s")"
    }
}

private extension String {
    var nonEmpty: String? { isEmpty ? nil : self }
}
