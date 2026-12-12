import Foundation

/// What a Claude Code session is doing, read from the end of its transcript (spec CS-11): the
/// step it runs now, and the first line of its last answer. Nothing of it is logged.
enum ClaudeSessionActivity {
    /// Only the end of the transcript is read.
    static let tailLength = 200_000

    struct Reading: Equatable, Sendable {
        var activity: String?
        var answer: String?
        /// The last answer's whole text, for its first lines (spec CN-20); not compared, not logged.
        var fullAnswer: String?
        /// When it last edited a file, since your last prompt (spec CS-34).
        var lastEdit: Date?
    }

    static let editTools: Set<String> = ["Edit", "MultiEdit", "Write", "NotebookEdit"]

    /// When the file was last written; stat() reads no extended attributes, unlike attributesOfItem (spec RF-23).
    static func lastWritten(_ path: String) -> Date? {
        var info = stat()
        guard stat(path, &info) == 0 else { return nil }
        let time = info.st_mtimespec
        return Date(timeIntervalSince1970: TimeInterval(time.tv_sec) + TimeInterval(time.tv_nsec) / 1_000_000_000)
    }

    static func read(fileAt path: String) -> Reading {
        guard let handle = FileHandle(forReadingAtPath: path) else { return Reading() }
        defer { try? handle.close() }
        let size = (try? handle.seekToEnd()) ?? 0
        try? handle.seek(toOffset: size > UInt64(tailLength) ? size - UInt64(tailLength) : 0)
        let data = (try? handle.readToEnd()) ?? Data()
        let text = ClaudeTranscript.wholeLines(in: data, cutAtStart: size > UInt64(tailLength), cutAtEnd: false)
        var reading = parse(text)
        reading.lastEdit = lastEdit(in: text)
        return reading
    }

    /// The newest file edit's time in the turn since your last prompt; nil without one (spec CS-34).
    static func lastEdit(in text: String) -> Date? {
        for line in text.split(separator: "\n").reversed() {
            guard line.contains("\"type\""), let data = line.data(using: .utf8),
                  let entry = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any],
                  entry["isSidechain"] as? Bool != true, let message = entry["message"] as? [String: Any]
            else { continue }
            let content = message["content"] as? [[String: Any]] ?? []
            switch entry["type"] as? String {
            case "user":
                // A tool's result is not your prompt.
                if !content.contains(where: { $0["type"] as? String == "tool_result" }) { return nil }
            case "assistant":
                if content.contains(where: { $0["type"] as? String == "tool_use" && editTools.contains($0["name"] as? String ?? "") }) {
                    return (entry["timestamp"] as? String).flatMap(ClaudeUsageParser.date(from:)) ?? Date()
                }
            default: break
            }
        }
        return nil
    }

    /// The newest assistant entry tells the step (its last tool call); the newest text is the answer.
    static func parse(_ text: String) -> Reading {
        var reading = Reading()
        var sawAssistant = false
        for line in text.split(separator: "\n").reversed() {
            guard line.contains("\"assistant\""), let data = line.data(using: .utf8),
                  let entry = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any],
                  entry["type"] as? String == "assistant", entry["isSidechain"] as? Bool != true,
                  let content = (entry["message"] as? [String: Any])?["content"] as? [[String: Any]]
            else { continue }
            if !sawAssistant {
                sawAssistant = true
                if let tool = content.last(where: { $0["type"] as? String == "tool_use" }) {
                    reading.activity = describe(tool: tool["name"] as? String ?? "", input: tool["input"] as? [String: Any] ?? [:])
                }
            }
            let texts = content.compactMap { $0["type"] as? String == "text" ? $0["text"] as? String : nil }
            if let index = texts.lastIndex(where: { firstLine($0) != nil }) {
                reading.answer = firstLine(texts[index])
                reading.fullAnswer = texts[index]
                break
            }
        }
        return reading
    }

    /// "Editing NotchView.swift", "Running: Build the app", "Searching the code"…
    static func describe(tool: String, input: [String: Any]) -> String {
        let file = (input["file_path"] as? String ?? input["notebook_path"] as? String).map { ($0 as NSString).lastPathComponent }
        switch tool {
        case "Edit", "MultiEdit", "Write", "NotebookEdit": return file.map { "Editing \($0)" } ?? "Editing a file"
        case "Read": return file.map { "Reading \($0)" } ?? "Reading a file"
        case "Bash":
            guard let what = (input["description"] as? String).flatMap(firstLine) else { return "Running a command" }
            return "Running: " + what
        case "Grep", "Glob", "LS": return "Searching the code"
        case "WebFetch", "WebSearch": return "Looking on the web"
        case "Task", "Agent": return "Running an agent"
        case "TodoWrite": return "Planning the steps"
        default: return tool.isEmpty ? "Working" : "Using \(tool)"
        }
    }

    /// The first line with words, without Markdown marks, at most 120 characters.
    /// The first `count` lines with text, Markdown marks and code fences left out (spec CN-20).
    static func firstLines(_ text: String, count: Int) -> String? {
        var lines: [String] = []
        for line in text.split(whereSeparator: \.isNewline) where lines.count < count {
            guard !line.trimmingCharacters(in: .whitespaces).hasPrefix("```"), let clean = firstLine(String(line)) else { continue }
            lines.append(String(clean.prefix(160)))
        }
        return lines.isEmpty ? nil : lines.joined(separator: "\n")
    }

    static func firstLine(_ text: String) -> String? {
        let marks = CharacterSet(charactersIn: "#*>`-_ ").union(.whitespaces)
        for line in text.split(whereSeparator: \.isNewline) {
            let clean = line.trimmingCharacters(in: marks).replacingOccurrences(of: "**", with: "").replacingOccurrences(of: "`", with: "")
            if !clean.isEmpty { return String(clean.prefix(120)) }
        }
        return nil
    }
}

extension ClaudeSession {
    /// Still on a task, or waiting for your answer. One cut off (Esc, its window closed) sends no
    /// event: quiet for too long, it no longer counts (spec CL-24, KA-17).
    func isAtWork(now: Date = Date()) -> Bool {
        let quietLimit: TimeInterval
        switch state {
        case .working: quietLimit = 15 * 60
        case .asks, .needsYou, .background: quietLimit = 2 * 3600
        case .ready, .finished: return false
        }
        if now.timeIntervalSince(lastEvent) < quietLimit { return true }
        guard let written = transcript.flatMap(ClaudeSessionActivity.lastWritten) else { return false }
        return now.timeIntervalSince(written) < quietLimit
    }
}

extension ClaudeSessionService {
    /// The usage ring goes this long after the last session stopped (spec CL-24, CL-27).
    static let idleAfter: TimeInterval = 2 * 60

    /// A session is at work, or was within two minutes (spec CL-20, CL-24); nil while no session
    /// has reported in since Wingmate started.
    func isBusy(now: Date = Date()) -> Bool? {
        if sessions.contains(where: { $0.isAtWork(now: now) || awaitsDeploy($0) }) { return true }
        return lastWork.map { now.timeIntervalSince($0) < Self.idleAfter }
    }

    /// The sessions beside the usage ring: while one works, a deploy shows or a new one dropped
    /// them down; gone two minutes after the last work, like the ring (spec CS-27, CL-24).
    func notchSessions(now: Date = Date()) -> [ClaudeSession] {
        guard ClaudeSessionSettings.shared.listsSessions else { return [] }
        let rows = running(now: now)
        guard popupShown || isBusy(now: now) == true || rows.contains(where: { $0.deploy?.isOnRing(now: now) == true || $0.awaitsDeploy })
        else { return [] }
        return rows
    }

    /// A session is at work or a deploy runs: Keep Awake waits for them (spec KA-17).
    func hasUnfinishedWork(now: Date = Date()) -> Bool {
        sessions.contains { $0.isAtWork(now: now) } || deploys.contains { $0.phase(now: now) == .deploying }
    }
}

extension ClaudeSessionService {
    /// Done (Ready or Finished, the green tick) longer than ten minutes ago: not listed until it
    /// works again, also a Claude Code found running long ago (spec CS-6, CL-45).
    nonisolated static func isListed(_ session: ClaudeSession, now: Date) -> Bool {
        session.deploy != nil || session.awaitsDeploy || ![.ready, .finished].contains(session.state)
            || now.timeIntervalSince(session.since) < finishedListTime
    }

    /// A session's project: its folder's name; the key of its ring (spec CL-40).
    nonisolated static func projectName(_ folder: String) -> String {
        let name = (folder as NSString).lastPathComponent
        return name.isEmpty ? "Claude Code" : String(name.prefix(60))
    }
}
