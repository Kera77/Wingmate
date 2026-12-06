import Foundation
#if canImport(FoundationModels)
import FoundationModels
#endif

/// Apple's on-device model: free, offline, nothing leaves the Mac (spec AI-41).
enum AppleOnDevice {
    /// Why it cannot answer on this Mac; nil: it can.
    static var unavailableReason: String? {
        #if canImport(FoundationModels)
        guard #available(macOS 26.0, *) else { return "Apple's on-device model needs macOS 26 or later." }
        switch SystemLanguageModel.default.availability {
        case .available: return nil
        case .unavailable(.deviceNotEligible): return "This Mac does not support Apple Intelligence."
        case .unavailable(.appleIntelligenceNotEnabled): return "Apple Intelligence is off. Turn it on in System Settings."
        case .unavailable(.modelNotReady): return "Apple's on-device model is still downloading. Try again later."
        case .unavailable: return "Apple's on-device model is not available."
        }
        #else
        return "Apple's on-device model needs macOS 26 or later."
        #endif
    }

    /// Its context is small: only the last few turns go with the question (spec AI-41).
    static let keptTurns = 3
    static let keptCharacters = 6000

    /// The earlier turns, newest kept, as one prompt with the new question.
    static func prompt(_ question: String, after messages: [ChatMessage]) -> String {
        let earlier = messages.filter { !$0.isError && !$0.text.isEmpty }.suffix(keptTurns * 2)
        var history = earlier.map { ($0.role == .user ? "User: " : "Assistant: ") + $0.text }.joined(separator: "\n\n")
        if history.count > keptCharacters { history = String(history.suffix(keptCharacters)) }
        return history.isEmpty ? question : "Earlier in this conversation:\n\n\(history)\n\nUser: \(question)"
    }

    /// Streams the answer, each time the whole text so far.
    static func answer(_ prompt: String, onText: @escaping @MainActor (String) -> Void) async throws {
        #if canImport(FoundationModels)
        guard #available(macOS 26.0, *) else { return }
        let session = LanguageModelSession(instructions: "You are a helpful assistant. Answer concisely, in the language of the question.")
        for try await snapshot in session.streamResponse(to: prompt) {
            await onText(snapshot.content)
        }
        #endif
    }
}

extension ClaudeChatService {
    func stop() {
        guard let id = workingID else { return }
        process?.terminate()
        appleTask?.cancel()
        let partial = chats.first { $0.id == id }?.messages.last?.text ?? ""
        finish(id, text: partial.isEmpty ? "Stopped." : partial, sessionID: nil, isError: false)
    }

    /// Asks Apple's on-device model (spec AI-41).
    func runAppleOnDevice(prompt: String, files: [URL], chatID: UUID) {
        if let reason = AppleOnDevice.unavailableReason {
            finish(chatID, text: reason, sessionID: nil, isError: true)
            return
        }
        guard files.isEmpty else {
            finish(chatID, text: "Apple's on-device model cannot read attachments.", sessionID: nil, isError: true)
            return
        }
        // The question and the empty answer just added are not history.
        let earlier = Array((chats.first { $0.id == chatID }?.messages ?? []).dropLast(2))
        let full = AppleOnDevice.prompt(prompt, after: earlier)
        appleTask = Task { [weak self] in
            do {
                try await AppleOnDevice.answer(full) { text in self?.apply(.replace(text), to: chatID) }
                guard !Task.isCancelled else { return }
                let text = self?.chats.first { $0.id == chatID }?.messages.last?.text ?? ""
                self?.finish(chatID, text: text, sessionID: nil, isError: false)
            } catch {
                guard !Task.isCancelled else { return }
                self?.finish(chatID, text: "Apple's on-device model could not answer: \(error.localizedDescription)",
                             sessionID: nil, isError: true)
            }
        }
    }
}
