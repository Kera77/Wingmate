import Foundation

/// zsh starts with Wingmate's own ZDOTDIR, whose .zshenv puts the user's ZDOTDIR back, loads
/// their .zshenv and adds two hooks that mark where each command starts and ends (spec TE-12).
/// The user's .zprofile, .zshrc and .zlogin then load as usual, from their own folder.
enum TerminalShellIntegration {
    static let script = """
    # Wingmate Terminal: marks where each command starts and ends (spec TE-12).
    if [[ -n "$WINGMATE_USER_ZDOTDIR" ]]; then
      ZDOTDIR="$WINGMATE_USER_ZDOTDIR"
    else
      unset ZDOTDIR
    fi
    unset WINGMATE_USER_ZDOTDIR
    if [[ -f "${ZDOTDIR:-$HOME}/.zshenv" ]]; then
      source "${ZDOTDIR:-$HOME}/.zshenv"
    fi
    if [[ -o interactive ]]; then
      _wingmate_precmd() {
        local code=$?
        [[ -n "$_wingmate_running" ]] && printf '\\e]133;D;%s\\a' "$code"
        _wingmate_running=
      }
      _wingmate_preexec() {
        _wingmate_running=1
        printf '\\e]133;C;%s\\a' "${1//[[:cntrl:]]/ }"
      }
      typeset -ga precmd_functions preexec_functions
      precmd_functions=(_wingmate_precmd $precmd_functions)
      preexec_functions+=(_wingmate_preexec)
    fi

    """

    /// The folder to start zsh with, written once per launch; nil when it cannot be written.
    @MainActor static let folder: String? = {
        guard let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first else { return nil }
        let folder = support.appendingPathComponent("Wingmate/TerminalShell", isDirectory: true)
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            try script.write(to: folder.appendingPathComponent(".zshenv"), atomically: true, encoding: .utf8)
            return folder.path
        } catch {
            DiagnosticsLog.append("terminal", "shell integration not written: \(error.localizedDescription)")
            return nil
        }
    }()

    /// The environment that starts zsh with the marks.
    @MainActor static func environment(shell: String) -> [String] {
        guard (shell as NSString).lastPathComponent == "zsh", let folder else { return [] }
        var environment = ["ZDOTDIR=\(folder)"]
        if let own = ProcessInfo.processInfo.environment["ZDOTDIR"] { environment.append("WINGMATE_USER_ZDOTDIR=\(own)") }
        return environment
    }

    /// One OSC 133 mark: a command started (with its text) or ended (with its exit code).
    enum Mark: Equatable {
        case started(String)
        case ended(Int32?)
    }

    /// The text after "133;".
    static func mark(_ payload: String) -> Mark? {
        let parts = payload.split(separator: ";", maxSplits: 1, omittingEmptySubsequences: false)
        switch parts.first {
        case "C": return .started(parts.count > 1 ? String(parts[1]) : "")
        case "D": return .ended(parts.count > 1 ? Int32(parts[1]) : nil)
        default: return nil
        }
    }
}

/// One finished command of a panel (spec TE-13, TE-15, TE-17). Only in memory (spec TE-8).
struct TerminalRun: Equatable, Sendable {
    let command: String
    let exitCode: Int32?
    let output: String
    let duration: TimeInterval

    var failed: Bool { (exitCode ?? 0) != 0 }

    /// What the AI gets to explain a failure: the last 80 lines, at most 6000 characters (spec TE-17).
    var explainPrompt: String {
        let lines = output.split(separator: "\n", omittingEmptySubsequences: false).suffix(80).joined(separator: "\n")
        let tail = String(lines.suffix(6000))
        return "This command failed in my terminal (exit \(exitCode.map(String.init) ?? "?")). "
            + "Explain briefly why, and how to fix it.\n\nCommand:\n\(command)\n\nOutput:\n```\n\(tail)\n```"
    }
}
