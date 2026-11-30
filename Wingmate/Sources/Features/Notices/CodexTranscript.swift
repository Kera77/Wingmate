import Foundation

/// What a Codex turn finished, for the swiped-down "ChatGPT finished" (spec CN-11, CN-12): the
/// last prompt and the answer's first line. Nothing of it is logged.
enum CodexTranscript {
    /// Only the end of the session file is read.
    static let tailLength = 400_000

    /// The answer from the hook's `last_assistant_message`, else from the transcript; the prompt
    /// from the transcript, found by its path or by the session's id.
    nonisolated static func finishedWork(
        transcript: String?, session: String?, lastAnswer: String?
    ) -> (task: String?, answer: String?) {
        let path = transcript.flatMap { FileManager.default.fileExists(atPath: $0) ? $0 : nil }
            ?? session.flatMap { sessionFile(id: $0, in: sessionsFolder, now: Date()) }
        let text = path.map(tail(ofFileAt:)) ?? ""
        let work = parse(text)
        let answer = lastAnswer.flatMap(ClaudeSessionActivity.firstLine) ?? work.answer
        return (work.task, answer)
    }

    nonisolated static var sessionsFolder: URL {
        CodexHook.folder.appendingPathComponent("sessions")
    }

    /// The newest prompt (`user_message`) and the newest answer (`task_complete` or `agent_message`).
    nonisolated static func parse(_ text: String) -> (task: String?, answer: String?) {
        var task: String?
        var answer: String?
        for line in text.split(separator: "\n").reversed() {
            guard task == nil || answer == nil, line.contains("\"event_msg\""), let data = line.data(using: .utf8),
                  let entry = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any],
                  let payload = entry["payload"] as? [String: Any]
            else { continue }
            switch payload["type"] as? String {
            case "user_message" where task == nil:
                task = (payload["message"] as? String).flatMap(oneLine)
            case "task_complete" where answer == nil:
                answer = (payload["last_agent_message"] as? String).flatMap(ClaudeSessionActivity.firstLine)
            case "agent_message" where answer == nil:
                answer = (payload["message"] as? String).flatMap(ClaudeSessionActivity.firstLine)
            default:
                break
            }
            if task != nil, answer != nil { break }
        }
        return (task, answer)
    }

    /// The prompt on one line, at most 220 characters (as CN-10's).
    nonisolated static func oneLine(_ text: String) -> String? {
        let line = text.split(whereSeparator: \.isWhitespace).joined(separator: " ")
        return line.isEmpty ? nil : String(line.prefix(220))
    }

    /// The session's file (`rollout-…-<id>.jsonl`) in today's or yesterday's folder.
    nonisolated static func sessionFile(id: String, in folder: URL, now: Date) -> String? {
        guard !id.isEmpty, !id.contains("/") else { return nil }
        let calendar = Calendar(identifier: .gregorian)
        for back in 0...1 {
            guard let day = calendar.date(byAdding: .day, value: -back, to: now) else { continue }
            let parts = calendar.dateComponents([.year, .month, .day], from: day)
            let dayFolder = folder
                .appendingPathComponent(String(format: "%04d", parts.year ?? 0))
                .appendingPathComponent(String(format: "%02d", parts.month ?? 0))
                .appendingPathComponent(String(format: "%02d", parts.day ?? 0))
            let names = (try? FileManager.default.contentsOfDirectory(atPath: dayFolder.path)) ?? []
            if let name = names.first(where: { $0.hasSuffix("\(id).jsonl") }) {
                return dayFolder.appendingPathComponent(name).path
            }
        }
        return nil
    }

    private nonisolated static func tail(ofFileAt path: String) -> String {
        guard let handle = FileHandle(forReadingAtPath: path) else { return "" }
        defer { try? handle.close() }
        let size = (try? handle.seekToEnd()) ?? 0
        try? handle.seek(toOffset: size > UInt64(tailLength) ? size - UInt64(tailLength) : 0)
        let data = (try? handle.readToEnd()) ?? Data()
        return ClaudeTranscript.wholeLines(in: data, cutAtStart: size > UInt64(tailLength), cutAtEnd: false)
    }
}

extension NoticeService {
    /// "ChatGPT finished", with its task and answer read off the main thread (spec CN-11, CN-12).
    func showCodex(_ notice: StickyNotice, input: [String: Any]?) {
        guard let input else {
            show(notice)
            return
        }
        let transcript = input["transcript_path"] as? String
        let session = input["session_id"] as? String
        let last = input["last_assistant_message"] as? String
        Task { [weak self] in
            let work = await Task.detached {
                CodexTranscript.finishedWork(transcript: transcript, session: session, lastAnswer: last)
            }.value
            // The prompt is not shown, only the answer's first lines (spec CN-20).
            var shown = notice
            shown.answer = last.flatMap { ClaudeSessionActivity.firstLines($0, count: 3) } ?? work.answer
            self?.show(shown)
        }
    }
}
