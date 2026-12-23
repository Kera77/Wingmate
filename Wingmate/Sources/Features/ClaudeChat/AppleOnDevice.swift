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

    /// It runs offline and sees none of the user's data: it says so instead of echoing (spec AI-48).
    static func instructions(now: Date = Date()) -> String {
        "You are the assistant in Wingmate, a Mac app. You run on this Mac, offline: you cannot see the user's "
            + "calendar, mail, files, the web or the weather. When asked for those, say so briefly and offer what you "
            + "can do instead. Answer concisely, in the same language as the user's question. "
            + "Today is \(now.formatted(date: .complete, time: .omitted))."
    }

    /// The earlier turns as user/assistant pairs, newest kept (spec AI-48).
    static func history(_ messages: [ChatMessage]) -> [(role: ChatMessage.Role, text: String)] {
        let kept = messages.filter { !$0.isError && !$0.text.isEmpty }.suffix(keptTurns * 2)
        return kept.map { ($0.role, $0.text) }
    }

    /// Streams the answer, each time the whole text so far. The earlier turns go in as the model's
    /// own conversation: written into the prompt its guardrails often refused them (spec AI-48).
    static func answer(_ question: String, after messages: [ChatMessage],
                       onText: @escaping @MainActor (String) -> Void) async throws {
        #if canImport(FoundationModels)
        guard #available(macOS 26.0, *) else { return }
        func text(_ content: String) -> [Transcript.Segment] { [.text(Transcript.TextSegment(content: content))] }
        var entries: [Transcript.Entry] = [
            .instructions(Transcript.Instructions(segments: text(instructions()), toolDefinitions: []))
        ]
        for turn in history(messages) {
            entries.append(turn.role == .user
                ? .prompt(Transcript.Prompt(segments: text(turn.text)))
                : .response(Transcript.Response(assetIDs: [], segments: text(turn.text))))
        }
        let session = LanguageModelSession(transcript: Transcript(entries: entries))
        for try await snapshot in session.streamResponse(to: question) {
            await onText(snapshot.content)
        }
        #endif
    }
}

extension ClaudeChatService {
    func stop() {
        guard let id = workingID else { return }
        process?.terminate()
        pendingTask?.cancel()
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
        pendingTask = Task { [weak self] in
            do {
                try await AppleOnDevice.answer(prompt, after: earlier) { text in self?.apply(.replace(text), to: chatID) }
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
