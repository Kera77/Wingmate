import Foundation

/// Whether any AI's session on this Mac is in the middle of a task, read from the end of the logs
/// the AIs write (spec KA-18). Works for sessions Wingmate got no event from. Nothing is logged.
enum AISessionLogs {
    /// A log quiet for longer is a session that was cut off.
    static let quietLimit: TimeInterval = 15 * 60

    nonisolated static func anyAtWork(now: Date = Date()) -> Bool {
        // Only the AIs that write session logs (spec AI-44).
        let logged = [AIProvider.claude, .chatgpt].contains { provider in
            recentLogs(of: provider, now: now).contains { isAtWork(provider, log: tail(of: $0)) }
        }
        // Copilot and Cursor sessions count too (spec CS-36).
        return logged || geminiAtWork(lastWritten: GeminiUsage.lastWritten(), now: now) || OtherAgentLogs.anyAtWork(now: now)
    }

    /// agy keeps its conversations in databases Wingmate does not read: one written within the last
    /// minute is a turn in progress (spec AI-50).
    nonisolated static func geminiAtWork(lastWritten: Date?, now: Date) -> Bool {
        lastWritten.map { now.timeIntervalSince($0) < 60 } ?? false
    }

    /// - Parameter log: the end of a session's log, whole lines.
    nonisolated static func isAtWork(_ provider: AIProvider, log: String) -> Bool {
        let lines = log.split(separator: "\n").reversed()
        switch provider {
        case .claude:
            for line in lines where line.contains("\"assistant\"") || line.contains("\"user\"") {
                guard let entry = (try? JSONSerialization.jsonObject(with: Data(line.utf8))) as? [String: Any],
                      let type = entry["type"] as? String, ["assistant", "user"].contains(type), entry["isSidechain"] as? Bool != true
                else { continue }
                if type == "user" { return !line.contains("[Request interrupted by user") }
                let reason = (entry["message"] as? [String: Any])?["stop_reason"] as? String
                return reason == nil || reason == "tool_use" || reason == "pause_turn"
            }
            return false
        case .chatgpt:
            let ends = ["task_complete", "turn_complete", "turn_aborted"].map { "\"type\":\"\($0)\"" }
            let starts = ["task_started", "turn_started"].map { "\"type\":\"\($0)\"" }
            for line in lines {
                if ends.contains(where: line.contains) { return false }
                if starts.contains(where: line.contains) { return true }
            }
            // A long turn: its start is further back than what was read.
            return !lines.isEmpty
        case .gemini, .apple:
            return false
        }
    }

    private nonisolated static func recentLogs(of provider: AIProvider, now: Date) -> [URL] {
        guard provider == .claude || provider == .chatgpt else { return [] }
        let folder = provider == .claude ? ClaudeCodeHistory.projectsFolder : CodexCLI.home.appendingPathComponent("sessions")
        let keys: [URLResourceKey] = [.contentModificationDateKey]
        guard let files = FileManager.default.enumerator(at: folder, includingPropertiesForKeys: keys) else { return [] }
        return files.compactMap { $0 as? URL }.filter { file in
            guard file.pathExtension == "jsonl",
                  let written = try? file.resourceValues(forKeys: Set(keys)).contentModificationDate else { return false }
            return now.timeIntervalSince(written) < quietLimit
        }
    }

    private nonisolated static func tail(of file: URL) -> String {
        guard let handle = try? FileHandle(forReadingFrom: file) else { return "" }
        defer { try? handle.close() }
        let length = UInt64(ClaudeSessionActivity.tailLength)
        let size = (try? handle.seekToEnd()) ?? 0
        try? handle.seek(toOffset: size > length ? size - length : 0)
        let data = (try? handle.readToEnd()) ?? Data()
        return ClaudeTranscript.wholeLines(in: data, cutAtStart: size > length, cutAtEnd: false)
    }
}
