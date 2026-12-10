import Foundation
import Testing
@testable import Wingmate

/// The Terminal's marks, saved commands and the failure prompt (spec TE-12, TE-14, TE-17).
struct TerminalExtrasTests {
    @Test func marksFromTheShell() {
        #expect(TerminalShellIntegration.mark("C;npm run build") == .started("npm run build"))
        #expect(TerminalShellIntegration.mark("C;echo a;b") == .started("echo a;b"))
        #expect(TerminalShellIntegration.mark("D;1") == .ended(1))
        #expect(TerminalShellIntegration.mark("D") == .ended(nil))
        #expect(TerminalShellIntegration.mark("A") == nil)
    }

    @Test func savedCommandRunsInItsFolder() {
        #expect(TerminalCommand(name: "", command: "ls").line == "ls")
        let line = TerminalCommand(name: "Dev", command: "npm run dev", folder: "/tmp/it's").line
        #expect(line == #"cd '/tmp/it'\''s' && npm run dev"#)
        #expect(TerminalCommand(name: "", command: "ls").title == "ls")
    }

    @Test func savedCommandsKeep() {
        let name = "TerminalExtrasTests-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name) ?? .standard
        defer { defaults.removePersistentDomain(forName: name) }
        let commands = [TerminalCommand(name: "Pull", command: "git pull", folder: "~/code")]
        TerminalCommand.save(commands, to: defaults)
        #expect(TerminalCommand.load(from: defaults) == commands)
    }

    @Test func explainPromptKeepsTheEnd() {
        let output = (1...200).map { "line \($0)" }.joined(separator: "\n")
        let run = TerminalRun(command: "make", exitCode: 2, output: output, duration: 12)
        #expect(run.failed)
        #expect(run.explainPrompt.contains("exit 2"))
        #expect(run.explainPrompt.contains("line 200"))
        #expect(!run.explainPrompt.contains("line 120\n"))
        #expect(!TerminalRun(command: "ls", exitCode: 0, output: "", duration: 1).failed)
    }

    @Test func doneNoticeBelongsToTerminal() {
        #expect(WingmateAlert.terminalDone.belongs(to: .terminal))
    }
}
