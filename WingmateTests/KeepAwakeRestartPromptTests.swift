import Foundation
import Testing
@testable import Wingmate

/// Keep Awake's Restart beside the notch, the finished task far back in a long transcript (spec KA-16, CN-17).
@MainActor
struct KeepAwakeRestartPromptTests {
    @Test func aKeepAwakeWithAnEndOffersRestartBeforeStop() {
        var glance = ToolsGlance()
        glance.awake = true
        glance.awakeUntil = Date().addingTimeInterval(600)
        #expect(glance.controls == [.restartAwake, .endAwake])
        glance.awakeUntil = nil
        #expect(glance.controls == [.endAwake])
    }

    @Test func aPromptBeforeTheTailIsFound() throws {
        let prompt = #"{"type":"user","isSidechain":false,"message":{"role":"user","content":"Ship the release"},"#
            + #""timestamp":"2026-11-29T01:00:00Z"}"#
        let filler = #"{"type":"assistant","isSidechain":false,"message":{"role":"assistant","content":"#
            + #"[{"type":"tool_use","name":"Bash","input":{"command":""# + String(repeating: "x", count: 10_000) + #""}}]}}"#
        // The prompt first, then more tool output than the tail holds.
        let lines = [prompt] + Array(repeating: filler, count: ClaudeTranscript.tailLength / 10_000 * 2 + 10)
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("cn17-\(UUID().uuidString).jsonl")
        try lines.joined(separator: "\n").write(to: url, atomically: true, encoding: .utf8)
        defer { try? FileManager.default.removeItem(at: url) }
        #expect(ClaudeTranscript.summary(ofFileAt: url.path).task == "Ship the release")
    }
}
