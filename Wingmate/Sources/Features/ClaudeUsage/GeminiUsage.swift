import Foundation

/// Gemini's limits from `agy usage --json` and whether the Antigravity CLI is at work (spec AI-49, AI-50).
enum GeminiUsage {
    /// The CLI's limits: a weekly bucket per model group, as usage rows. Empty without agy or sign-in.
    nonisolated static func read() -> [UsageLimit] {
        guard let program = GeminiCLI.locate(),
              let result = ProcessRunner.run(program.path, ["usage", "--json"], timeout: 30), result.succeeded
        else { return [] }
        return limits(from: result.output)
    }

    /// `{"command":{"data":{"groups":[{"name","buckets":[{"id","remaining_fraction","reset_time"}]}]}}}`.
    nonisolated static func limits(from data: Data) -> [UsageLimit] {
        guard let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let command = object["command"] as? [String: Any], let body = command["data"] as? [String: Any],
              let groups = body["groups"] as? [[String: Any]]
        else { return [] }
        let iso = ISO8601DateFormatter()
        return groups.flatMap { group in
            // "Gemini Models" reads as "Gemini"; the only window is weekly, which stands as Gemini's session.
            let name = (group["name"] as? String ?? "Gemini").replacingOccurrences(of: " Models", with: "")
            return (group["buckets"] as? [[String: Any]] ?? []).compactMap { bucket -> UsageLimit? in
                guard let id = bucket["id"] as? String, let left = (bucket["remaining_fraction"] as? NSNumber)?.doubleValue
                else { return nil }
                let days = bucket["window"] as? String == "weekly" ? "7 days" : (bucket["window"] as? String ?? "limit")
                return UsageLimit(
                    id: "gem_" + id, title: "\(name) · \(days)", utilization: max(0, min(100, (1 - left) * 100)),
                    resetsAt: (bucket["reset_time"] as? String).flatMap(iso.date(from:))
                )
            }
        }
    }

    static var conversations: URL {
        FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".gemini/antigravity-cli/conversations")
    }

    /// When agy last wrote a conversation (only file dates; nothing is read): Gemini is in use.
    nonisolated static func lastWritten() -> Date? {
        let files = (try? FileManager.default.contentsOfDirectory(
            at: conversations, includingPropertiesForKeys: [.contentModificationDateKey]
        )) ?? []
        return files.compactMap { try? $0.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate }.max()
    }
}
