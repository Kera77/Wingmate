import Foundation

/// Puts `wingmate-deploy` where any project can call it (spec CS-25), and the Claude Code skill
/// that asks Claude to report any deploy's steps with it (spec CS-26).
enum DeployCommandInstaller {
    static var commandURL: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appending(path: "Library/Application Support/Wingmate/bin/wingmate-deploy")
    }

    static var skillURL: URL {
        FileManager.default.homeDirectoryForCurrentUser.appending(path: ".claude/skills/wingmate-deploy/SKILL.md")
    }

    /// Marks the skill as Wingmate's, so turning it off removes only what Wingmate wrote.
    static let marker = "<!-- Written by Wingmate (spec CS-26); turning off its setting removes it. -->"

    /// At launch and when the setting changes; off the main thread, never fails loudly.
    static func sync(skill: Bool) {
        Task.detached(priority: .utility) {
            installCommand()
            if skill { installSkill() } else { removeSkill() }
        }
    }

    nonisolated static func installCommand() {
        guard let source = Bundle.main.url(forResource: "deploy-status", withExtension: "sh"),
              let data = try? Data(contentsOf: source)
        else { return }
        let target = commandURL
        guard (try? Data(contentsOf: target)) != data else { return }
        try? FileManager.default.createDirectory(at: target.deletingLastPathComponent(), withIntermediateDirectories: true)
        guard (try? data.write(to: target, options: .atomic)) != nil else { return }
        try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: target.path)
        DiagnosticsLog.append("claude-hook", "deploy command installed")
    }

    nonisolated static func installSkill() {
        let claude = FileManager.default.homeDirectoryForCurrentUser.appending(path: ".claude")
        guard FileManager.default.fileExists(atPath: claude.path) else { return }
        let text = skillText(command: commandURL.path)
        let target = skillURL
        if let current = try? String(contentsOf: target, encoding: .utf8) {
            // Someone else's skill of the same name stays.
            guard current.contains(marker), current != text else { return }
        }
        try? FileManager.default.createDirectory(at: target.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? text.write(to: target, atomically: true, encoding: .utf8)
        DiagnosticsLog.append("claude-hook", "deploy skill installed")
    }

    nonisolated static func removeSkill() {
        let target = skillURL
        guard let current = try? String(contentsOf: target, encoding: .utf8), current.contains(marker) else { return }
        try? FileManager.default.removeItem(at: target.deletingLastPathComponent())
        DiagnosticsLog.append("claude-hook", "deploy skill removed")
    }

    nonisolated static func skillText(command: String) -> String {
        let run = "\"\(command)\""
        return """
        ---
        name: wingmate-deploy
        description: Report a deploy's progress to Wingmate (the notch app). Use whenever you deploy, release, \
        publish or ship anything, in any project, so its steps show at the notch.
        ---
        \(marker)

        Wingmate shows a running deploy step by step at the notch. Report every deploy, release or
        publish you run, in any project, with the project's own steps. The command never fails, so it
        cannot break the deploy; if it is missing, skip it.

        1. Before the first step, name the deploy and list its steps in order:
           `\(run) start "Deploy 2.4.0" "Tests" "Build" "Upload" "Verify"`
        2. At the start of each step: `\(run) step <n> "<name>"`. Add `--ci` to the step that waits for
           GitHub Actions on the pushed commit, so Wingmate follows those runs.
        3. If a step fails and you stop: `\(run) fail "<first line of the error>"`.
        4. After the last step succeeds: `\(run) done`.

        Steps may also be given one by one without a list: `\(run) step "<name>"` is the next step.
        Never put secrets, tokens or command output in the names or the error.

        """
    }
}
