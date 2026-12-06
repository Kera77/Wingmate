import Foundation

/// Gemini through Google's Antigravity CLI (`agy`), with the Google account it is signed in with (spec AI-40).
enum GeminiCLI {
    static func locate() -> URL? {
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        let candidates = [
            home + "/.local/bin/agy", home + "/.antigravity/bin/agy", "/opt/homebrew/bin/agy", "/usr/local/bin/agy",
            "/Applications/Antigravity.app/Contents/Resources/bin/agy"
        ]
        return candidates.first(where: FileManager.default.isExecutableFile(atPath:)).map { URL(fileURLWithPath: $0) }
    }

    static let missing = "Gemini needs the Antigravity CLI (agy). The Antigravity app does not include it: "
        + "install it separately, then sign in."

    /// Google's install page for agy (spec AI-45).
    static let installPage = URL(string: "https://antigravity.google/docs/cli/install")!

    /// One headless turn: tools that need approval are refused, so nothing is changed (spec AI-40).
    static func arguments(prompt: String, conversation: String?, model: String?, thinksHarder: Bool) -> [String] {
        var arguments = ["-p", prompt, "--output-format", "stream-json"]
        if let conversation { arguments += ["--conversation", conversation] }
        if let model { arguments += ["--model", model] }
        if thinksHarder { arguments += ["--effort", "high"] }
        return arguments
    }

    private static let modelsKey = "aiGeminiModels"

    /// The slugs `agy models` listed last time (spec AI-40); read in the background by `refreshModels`.
    static func models() -> [AIModel] {
        (UserDefaults.standard.stringArray(forKey: modelsKey) ?? []).map { AIModel(id: $0, title: $0) }
    }

    static func refreshModels() {
        guard let program = locate() else { return }
        Task.detached {
            guard let result = ProcessRunner.run(program.path, ["models"], timeout: 15), result.succeeded else { return }
            let slugs = modelSlugs(in: String(bytes: result.output, encoding: .utf8) ?? "")
            if !slugs.isEmpty { UserDefaults.standard.set(slugs, forKey: modelsKey) }
        }
    }

    /// The first word of each line that looks like a model slug.
    nonisolated static func modelSlugs(in text: String) -> [String] {
        text.split(separator: "\n").compactMap { line in
            let word = line.split(whereSeparator: { $0 == " " || $0 == "\t" }).first.map(String.init) ?? ""
            let isSlug = word.contains("-") && word.allSatisfy { $0.isLowercase || $0.isNumber || $0 == "-" || $0 == "." }
            return isSlug ? word : nil
        }
    }

    /// The program in Terminal, to sign in once.
    static func signIn() {
        guard let program = locate() else { return }
        AppleScriptRunner.runInTerminal([program.path])
    }
}

/// `agy --output-format stream-json` lines (spec AI-40).
enum GeminiStream {
    static func event(fromLine line: String) -> ClaudeStream.Event? {
        guard let data = line.data(using: .utf8),
              let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let type = object["event"] as? String
        else { return nil }
        switch type {
        case "init":
            return (object["conversation_id"] as? String).map { .session($0) }
        case "step_update":
            guard let step = object["step_update"] as? [String: Any], step["step_type"] as? String == "agent_response",
                  let text = step["text_delta"] as? String, !text.isEmpty
            else { return nil }
            return .delta(text)
        case "result":
            let result = object["result"] as? [String: Any] ?? [:]
            let status = result["status"] as? String ?? "SUCCESS"
            if status != "SUCCESS" {
                let error = result["error"] as? [String: Any]
                let message = error?["message"] as? String ?? result["error"] as? String ?? "Gemini could not answer (\(status))."
                return .result(text: message, sessionID: result["conversation_id"] as? String, isError: true)
            }
            // The whole answer: it replaces the pieces, and the program's end finishes the chat.
            let response = result["response"] as? String ?? ""
            return response.isEmpty
                ? .result(text: "", sessionID: result["conversation_id"] as? String, isError: false) : .replace(response)
        default:
            return nil
        }
    }
}

extension ClaudeChatService {
    /// The folder the chats run in.
    static var chatFolder: URL {
        let folder = defaultFolder.appendingPathComponent(ClaudeCLI.folderName, isDirectory: true)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return folder
    }

    /// Gemini through the Antigravity CLI (spec AI-40).
    func runGemini(prompt: String, chatID: UUID) {
        guard let program = GeminiCLI.locate() else {
            finish(chatID, text: GeminiCLI.missing, sessionID: nil, isError: true)
            return
        }
        let chat = chats.first { $0.id == chatID }
        let arguments = GeminiCLI.arguments(
            prompt: prompt, conversation: chat?.sessionID, model: chat?.model, thinksHarder: thinksHarder
        )
        launch(program, arguments: arguments, folder: Self.chatFolder, chatID: chatID, parse: GeminiStream.event(fromLine:))
    }

    /// The services shown in the AI module, never none (spec AI-42).
    var shownProviders: [AIProvider] {
        let shown = AIProvider.allCases.filter { !hiddenProviders.contains($0) }
        return shown.isEmpty ? [.claude] : shown
    }

    /// Shows or hides a service; the default moves to a shown one (spec AI-42).
    func setShown(_ provider: AIProvider, _ isShown: Bool) {
        if isShown {
            hiddenProviders.remove(provider)
        } else if shownProviders.count > 1 {
            hiddenProviders.insert(provider)
        }
        if hiddenProviders.contains(self.provider), let first = shownProviders.first { self.provider = first }
    }
}
