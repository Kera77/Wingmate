import Foundation

extension ClaudeTranscript {
    /// The longest a prompt is looked for before the tail (spec CN-17).
    static let promptSearchLength: UInt64 = 64_000_000

    /// One long task can push its prompt before the tail: the file is read further back, piece by
    /// piece, until a prompt turns up (spec CN-17).
    static func earlierPrompt(in handle: FileHandle, tailStart: UInt64, tail: Data) -> String? {
        guard tailStart > 0 else { return nil }
        // The tail's first, cut line is read whole with the piece before it.
        var end = tailStart + UInt64(lineStart(in: tail) ?? tail.count)
        let limit = end > promptSearchLength ? end - promptSearchLength : 0
        while end > limit {
            let start = max(limit, end > UInt64(tailLength) ? end - UInt64(tailLength) : 0)
            try? handle.seek(toOffset: start)
            guard let data = try? handle.read(upToCount: Int(end - start)), !data.isEmpty else { return nil }
            let text = wholeLines(in: data, cutAtStart: start > 0, cutAtEnd: false)
            if let prompt = lastPrompt(in: text) { return prompt }
            guard start > limit, let cut = lineStart(in: data), cut < data.count else { return nil }
            end = start + UInt64(cut)
        }
        return nil
    }

    /// Where the first whole line of a piece starts.
    fileprivate static func lineStart(in data: Data) -> Int? {
        data.firstIndex(of: 0x0A).map { data.distance(from: data.startIndex, to: $0) + 1 }
    }
}
