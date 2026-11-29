import Foundation
import Testing
@testable import Wingmate

/// The finished task far back in a long session, the reset button in the arc, a device notice
/// opening the System module once (spec CN-15, RS-8, SO-11).
@MainActor
struct FinishedTaskResetSmartTests {
    @Test func thePromptIsFoundFarBeforeTheEnd() throws {
        let prompt = #"{"type":"user","message":{"role":"user","content":"Rename the build script"}}"#
        let output = #"{"type":"user","message":{"content":[{"type":"tool_result","content":""#
            + String(repeating: "x", count: 600_000) + #""}]}}"#
        let file = FileManager.default.temporaryDirectory.appendingPathComponent("wingmate-test-\(UUID()).jsonl")
        try [prompt, output].joined(separator: "\n").write(to: file, atomically: true, encoding: .utf8)
        defer { try? FileManager.default.removeItem(at: file) }
        #expect(ClaudeTranscript.summary(ofFileAt: file.path).task == "Rename the build script")
    }

    @Test func theEditorsTaggedBlocksAreLeftOut() {
        let line = #"{"type":"user","message":{"role":"user","content":["#
            + #"{"type":"text","text":"<ide_selection>let a = 1</ide_selection>"},"#
            + #"{"type":"text","text":"Explain this line"}]}}"#
        #expect(ClaudeTranscript.lastPrompt(in: line) == "Explain this line")
    }

    @Test func theResetButtonSitsInsideTheArcWithAGap() {
        let radius: CGFloat = 24
        let inset = ResizeCorner.buttonInset(radius: radius)
        let half = ResizeCorner.buttonSize / 2
        // The button's centre, measured from the arc's centre.
        let offset = radius - (inset + half)
        let farEdge = offset * 2.0.squareRoot() + half
        let arcInner = radius - ResizeCorner.arcInset - ResizeCorner.arcWidth / 2
        #expect(abs(arcInner - farEdge - ResizeCorner.buttonGap) < 0.01)
        #expect(inset + ResizeCorner.buttonSize <= radius + 12)
    }

    @Test func aDeviceNoticeOpensItsModuleOnce() {
        let device = SmartOpening.Choice(feature: .battery, key: "notice:device:bluetooth:Mouse")
        let message = SmartOpening.Choice(feature: .notifications, key: "notice:n42")
        #expect(!SmartOpening.opensEveryTime(device))
        #expect(SmartOpening.opensEveryTime(message))
        #expect(!SmartOpening.opensEveryTime(SmartOpening.Choice(feature: .battery, key: "battery:Mouse")))
    }
}
