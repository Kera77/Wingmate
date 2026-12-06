import Foundation
import Testing
@testable import Wingmate

@MainActor
struct GeminiAppleTests {
    @Test func geminiStreamGivesTheSessionTextAndEnd() {
        let initLine = #"{"event":"init","conversation_id":"c-1","init":{"cwd":"/tmp"}}"#
        #expect(GeminiStream.event(fromLine: initLine) == .session("c-1"))
        let chunk = #"{"event":"step_update","step_update":{"step_type":"agent_response","state":"ACTIVE","text_delta":"Hel"}}"#
        #expect(GeminiStream.event(fromLine: chunk) == .delta("Hel"))
        let tool = #"{"event":"step_update","step_update":{"step_type":"tool","tool_name":"read"}}"#
        #expect(GeminiStream.event(fromLine: tool) == nil)
        let done = #"{"event":"result","result":{"conversation_id":"c-1","status":"SUCCESS","response":"Hello"}}"#
        #expect(GeminiStream.event(fromLine: done) == .replace("Hello"))
        let failed = #"{"event":"result","result":{"status":"ERROR","error":{"message":"authentication required"}}}"#
        #expect(GeminiStream.event(fromLine: failed) == .result(text: "authentication required", sessionID: nil, isError: true))
    }

    @Test func geminiArgumentsContinueTheConversation() {
        let arguments = GeminiCLI.arguments(prompt: "Hi", conversation: "c-1", model: "gemini-x", thinksHarder: true)
        #expect(arguments == ["-p", "Hi", "--output-format", "stream-json", "--conversation", "c-1", "--model", "gemini-x",
                              "--effort", "high"])
        #expect(GeminiCLI.modelSlugs(in: "Available models:\ngemini-3.1-pro-high  (default)\ngemini-4-neon-high\n...") ==
            ["gemini-3.1-pro-high", "gemini-4-neon-high"])
    }

    @Test func appleKeepsOnlyTheLastTurns() {
        let messages = (1...10).map { ChatMessage(role: $0.isMultiple(of: 2) ? .assistant : .user, text: "m\($0)") }
        let history = AppleOnDevice.history(messages)
        #expect(history.map(\.text) == ["m5", "m6", "m7", "m8", "m9", "m10"])
        #expect(history.first?.role == .user)
        #expect(AppleOnDevice.history([]).isEmpty)
        #expect(AppleOnDevice.instructions().contains("offline"))
    }

    @Test func atLeastOneServiceStaysShown() throws {
        let defaults = try #require(UserDefaults(suiteName: "GeminiAppleTests-\(UUID().uuidString)"))
        let file = FileManager.default.temporaryDirectory.appendingPathComponent("chats-\(UUID().uuidString).json")
        let service = ClaudeChatService(file: file, defaults: defaults)
        for provider in AIProvider.allCases { service.setShown(provider, false) }
        #expect(service.shownProviders.count == 1)
        #expect(service.shownProviders.contains(service.provider))
        #expect(ClaudeChatService(file: file, defaults: defaults).hiddenProviders.count == 3)
    }
}
