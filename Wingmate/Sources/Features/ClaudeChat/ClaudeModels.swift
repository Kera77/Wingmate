import Foundation

/// Claude's models, always the newest of each family (spec AI-52): Anthropic's own list, asked for with the
/// login the usage is read with, so a new model shows without an update of Wingmate.
enum ClaudeModels {
    /// What shows until the list was read once; also there when it cannot be read.
    static let builtIn = [
        AIModel(id: "claude-fable-5-2", title: "Fable 5.2"),
        AIModel(id: "claude-opus-5-6", title: "Opus 5.6"),
        AIModel(id: "claude-sonnet-5-6", title: "Sonnet 5.6"),
        AIModel(id: "claude-haiku-5-5", title: "Haiku 5.5")
    ]
    private static let families = ["fable", "opus", "sonnet", "haiku"]
    private static let key = "aiClaudeModels"
    private static let endpoint = URL(string: "https://api.anthropic.com/v1/models?limit=1000")
    private static let interval: TimeInterval = 6 * 3600
    @MainActor private static var lastAsked = Date.distantPast

    static func list() -> [AIModel] {
        let stored = UserDefaults.standard.dictionary(forKey: key) as? [String: String] ?? [:]
        return newest(of: stored.map { AIModel(id: $0.key, title: $0.value) } + builtIn)
    }

    /// "claude-opus-5-6" or "claude-haiku-4-5-20251001" → the family and [5, 6]; nil for anything else.
    static func version(of id: String) -> (family: String, number: [Int])? {
        let parts = id.split(separator: "-")
        guard parts.count > 2, parts[0] == "claude", parts[1].allSatisfy(\.isLetter) else { return nil }
        let number = parts.dropFirst(2).prefix { $0.count <= 2 }.map { Int($0) }
        let date = parts.dropFirst(2 + number.count)
        guard !number.isEmpty, !number.contains(nil), date.count <= 1, date.allSatisfy({ $0.count == 8 && Int($0) != nil })
        else { return nil }
        return (String(parts[1]), number.compactMap(\.self))
    }

    /// One model per family: the highest version. The known families first, a new one after them.
    static func newest(of models: [AIModel]) -> [AIModel] {
        var best: [String: (model: AIModel, number: [Int])] = [:]
        for model in models {
            guard let (family, number) = version(of: model.id) else { continue }
            if let known = best[family], !known.number.lexicographicallyPrecedes(number) { continue }
            best[family] = (model, number)
        }
        let others = best.keys.filter { !families.contains($0) }.sorted()
        return (families + others).compactMap { best[$0]?.model }
    }

    /// The model an earlier choice stands for now: an alias of older chats ("opus") or an older version
    /// becomes the family's newest.
    static func current(_ id: String, in models: [AIModel]) -> String {
        let chosen = version(of: id)
        let family = chosen?.family ?? id
        guard let newest = models.first(where: { version(of: $0.id)?.family == family }), let number = version(of: newest.id)?.number,
              !number.lexicographicallyPrecedes(chosen?.number ?? [])
        else { return id }
        return newest.id
    }

    /// The models in Anthropic's answer, "Claude Opus 5.6" shown as "Opus 5.6".
    static func parse(_ data: Data) -> [AIModel] {
        let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any]
        return (root?["data"] as? [[String: Any]] ?? []).compactMap { model in
            guard let id = model["id"] as? String, let name = model["display_name"] as? String else { return nil }
            return AIModel(id: id, title: name.hasPrefix("Claude ") ? String(name.dropFirst(7)) : name)
        }
    }

    /// Asks for the list at most every six hours; a failure keeps the last one.
    @MainActor static func refreshIfDue(token: String) async {
        guard Date().timeIntervalSince(lastAsked) > interval, let endpoint else { return }
        lastAsked = Date()
        var request = URLRequest(url: endpoint)
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        request.setValue("oauth-2025-04-20", forHTTPHeaderField: "anthropic-beta")
        request.setValue("2023-06-01", forHTTPHeaderField: "anthropic-version")
        request.setValue("Wingmate", forHTTPHeaderField: "User-Agent")
        request.timeoutInterval = 20
        guard let (data, response) = try? await URLSession.shared.data(for: request) else {
            DiagnosticsLog.write("claude-models", "the model list could not be read")
            return
        }
        let found = newest(of: parse(data))
        DiagnosticsLog.write(
            "claude-models", "HTTP \((response as? HTTPURLResponse)?.statusCode ?? 0): " + found.map(\.id).joined(separator: ", ")
        )
        guard !found.isEmpty else { return }
        UserDefaults.standard.set(Dictionary(found.map { ($0.id, $0.title) }) { $1 }, forKey: key)
    }
}
