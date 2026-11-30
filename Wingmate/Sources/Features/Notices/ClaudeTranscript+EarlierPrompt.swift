import Foundation

extension ClaudeTranscript {
    /// The longest a prompt is looked for before the tail (spec CN-17).
    static let promptSearchLength: UInt64 = 64_000_000

    /// One long task can push its prompt before the tail: the file is read further back, piece by
    /// piece, until a prompt turns up (spec CN-17).
    static func earlierPrompt(in handle: FileHandle, tailStart: UInt64, tail: Data) -> String? {
        earlier(in: handle, tailStart: tailStart, tail: tail, find: lastPrompt(in:))
    }

    /// Reads further back before the tail, piece by piece, until `find` finds something.
    static func earlier(in handle: FileHandle, tailStart: UInt64, tail: Data, find: (String) -> String?) -> String? {
        guard tailStart > 0 else { return nil }
        // The tail's first, cut line is read whole with the piece before it.
        var end = tailStart + UInt64(lineStart(in: tail) ?? tail.count)
        let limit = end > promptSearchLength ? end - promptSearchLength : 0
        while end > limit {
            let start = max(limit, end > UInt64(tailLength) ? end - UInt64(tailLength) : 0)
            try? handle.seek(toOffset: start)
            guard let data = try? handle.read(upToCount: Int(end - start)), !data.isEmpty else { return nil }
            let text = wholeLines(in: data, cutAtStart: start > 0, cutAtEnd: false)
            if let found = find(text) { return found }
            guard start > limit, let cut = lineStart(in: data), cut < data.count else { return nil }
            end = start + UInt64(cut)
        }
        return nil
    }

    /// The session's newest name: the one given to it, else the one Claude Code's AI gave it (spec CN-20).
    static func sessionName(in text: String) -> String? {
        for line in text.split(separator: "\n").reversed() where line.contains("\"aiTitle\"") || line.contains("\"customTitle\"") {
            guard let data = line.data(using: .utf8),
                  let entry = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any]
            else { continue }
            let title = (entry["customTitle"] as? String) ?? (entry["aiTitle"] as? String)
            let clean = title?.split(whereSeparator: \.isWhitespace).joined(separator: " ")
            if let clean, !clean.isEmpty { return String(clean.prefix(120)) }
        }
        return nil
    }

    /// The session's name from its transcript file: the end first, and only with `deep` further back
    /// (the AI-given name is written early in a long session) (spec CS-15).
    static func sessionName(ofFileAt path: String, deep: Bool) -> String? {
        guard let handle = FileHandle(forReadingAtPath: path) else { return nil }
        defer { try? handle.close() }
        let size = (try? handle.seekToEnd()) ?? 0
        let tailStart = size > UInt64(tailLength) ? size - UInt64(tailLength) : 0
        try? handle.seek(toOffset: tailStart)
        let data = (try? handle.readToEnd()) ?? Data()
        let text = wholeLines(in: data, cutAtStart: tailStart > 0, cutAtEnd: false)
        if let name = sessionName(in: text) { return name }
        return deep ? earlier(in: handle, tailStart: tailStart, tail: data, find: sessionName(in:)) : nil
    }

    /// Where the first whole line of a piece starts.
    fileprivate static func lineStart(in data: Data) -> Int? {
        data.firstIndex(of: 0x0A).map { data.distance(from: data.startIndex, to: $0) + 1 }
    }
}
