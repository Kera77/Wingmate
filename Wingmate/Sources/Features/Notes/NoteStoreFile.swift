import Foundation
import SQLite3

/// Which list items of a note are checkboxes, and which are ticked, from Notes' own file (needs Full
/// Disk Access, like Mail): the note's HTML shows a checkbox as a plain bullet, and asking Shortcuts
/// shows a live activity in the menu bar (spec J-33). Read only; anything unexpected gives nil.
enum NoteStoreFile {
    private static var path: String { NSHomeDirectory() + "/Library/Group Containers/group.com.apple.notes/NoteStore.sqlite" }

    /// False without Full Disk Access.
    static var isReadable: Bool { FileHandle(forReadingAtPath: path) != nil }

    /// For each list item of the note, in order: nil a bullet, dash or number, otherwise whether it is
    /// ticked. Nil when the file cannot be read or is not yet as new as the note. Blocking.
    static func checks(of detail: NoteDetail) -> [Bool?]? {
        guard let key = detail.id.components(separatedBy: "/p").last.flatMap({ Int64($0) }) else { return nil }
        guard let row = read(note: key) else { return note("the note's file cannot be read") }
        guard abs(row.modified * 1000 - detail.modified) < 2000 else { return note("the note's file is older than the note") }
        guard let packed = unzipped(row.data), let parsed = parse([UInt8](packed)) else { return note("unknown format") }
        guard NativeNote.comparable(parsed.text) == NativeNote.comparable(detail.text) else { return note("another text") }
        return parsed.checks
    }

    /// Only the reason goes to the log, never anything of the note.
    private static func note(_ reason: String) -> [Bool?]? {
        DiagnosticsLog.append("notes", "checkboxes not known: \(reason)")
        return nil
    }

    private static func read(note key: Int64) -> (data: Data, modified: TimeInterval)? {
        var connection: OpaquePointer?
        defer { sqlite3_close(connection) }
        guard sqlite3_open_v2(path, &connection, SQLITE_OPEN_READONLY | SQLITE_OPEN_NOMUTEX, nil) == SQLITE_OK else { return nil }
        sqlite3_busy_timeout(connection, 500)
        var statement: OpaquePointer?
        let sql = "SELECT d.ZDATA, n.ZMODIFICATIONDATE1 FROM ZICCLOUDSYNCINGOBJECT n "
            + "JOIN ZICNOTEDATA d ON d.ZNOTE = n.Z_PK WHERE n.Z_PK = ?1"
        guard sqlite3_prepare_v2(connection, sql, -1, &statement, nil) == SQLITE_OK else { return nil }
        defer { sqlite3_finalize(statement) }
        sqlite3_bind_int64(statement, 1, key)
        guard sqlite3_step(statement) == SQLITE_ROW, let bytes = sqlite3_column_blob(statement, 0) else { return nil }
        let data = Data(bytes: bytes, count: Int(sqlite3_column_bytes(statement, 0)))
        return (data, Date(timeIntervalSinceReferenceDate: sqlite3_column_double(statement, 1)).timeIntervalSince1970)
    }

    /// Gzip without its ten byte header and eight byte end, as Notes writes it.
    static func unzipped(_ data: Data) -> Data? {
        guard data.count > 18, data.starts(with: [0x1F, 0x8B, 8, 0]) else { return nil }
        return try? (data.dropFirst(10).dropLast(8) as NSData).decompressed(using: .zlib) as Data
    }

    // MARK: - The note's protocol buffer

    /// Document (2) › note (3) › text (2) and style runs (5): length (1), paragraph style (2) with its
    /// kind (1: 100 dot, 101 dash, 102 number, 103 checkbox) and checkbox (5) with ticked (2).
    static func parse(_ bytes: [UInt8]) -> (text: String, checks: [Bool?])? {
        guard let document = fields(bytes[...])?.last(where: { $0.number == 2 }),
              let note = fields(document.bytes)?.last(where: { $0.number == 3 }), let parts = fields(note.bytes),
              let text = parts.first(where: { $0.number == 2 }).flatMap({ String(bytes: $0.bytes, encoding: .utf8) })
        else { return nil }
        var runs: [Run] = []
        for run in parts where run.number == 5 {
            guard let values = fields(run.bytes) else { return nil }
            let style = values.first { $0.number == 2 }.map { fields($0.bytes) ?? [] } ?? []
            let box = style.first { $0.number == 5 }.map { fields($0.bytes) ?? [] } ?? []
            runs.append(Run(
                end: (runs.last?.end ?? 0) + Int(clamping: values.first { $0.number == 1 }?.value ?? 0),
                kind: Int(clamping: style.first { $0.number == 1 }?.value ?? 0),
                isDone: box.first { $0.number == 2 }?.value == 1
            ))
        }
        // Lengths count UTF-16 units; a run may span several lines, so each line asks at its start.
        guard runs.last?.end == text.utf16.count else { return nil }
        var checks: [Bool?] = []
        var start = 0
        var index = 0
        for line in text.components(separatedBy: "\n") {
            while index < runs.count, runs[index].end <= start { index += 1 }
            if index < runs.count, (100...103).contains(runs[index].kind) {
                checks.append(runs[index].kind == 103 ? runs[index].isDone : nil)
            }
            start += line.utf16.count + 1
        }
        return (text, checks)
    }

    /// Where a style ends in the text, its kind, and whether its checkbox is ticked.
    private struct Run {
        let end: Int
        let kind: Int
        let isDone: Bool
    }

    private struct Field {
        let number: Int
        var value: UInt64 = 0
        var bytes: ArraySlice<UInt8> = []
    }

    private static func number(from bytes: inout ArraySlice<UInt8>) -> UInt64? {
        var value: UInt64 = 0
        for shift in stride(from: UInt64(0), to: 64, by: 7) {
            guard let byte = bytes.popFirst() else { return nil }
            value |= UInt64(byte & 0x7F) << shift
            if byte < 0x80 { return value }
        }
        return nil
    }

    /// Nil when the bytes are cut short or not a message.
    private static func fields(_ bytes: ArraySlice<UInt8>) -> [Field]? {
        var rest = bytes
        var result: [Field] = []
        func take(_ count: UInt64) -> ArraySlice<UInt8>? {
            guard count <= UInt64(rest.count) else { return nil }
            defer { rest = rest.dropFirst(Int(count)) }
            return rest.prefix(Int(count))
        }
        while !rest.isEmpty {
            guard let key = number(from: &rest) else { return nil }
            var field = Field(number: Int(clamping: key >> 3))
            switch key & 7 {
            case 0:
                guard let value = number(from: &rest) else { return nil }
                field.value = value
            case 1, 5: guard take(key & 7 == 1 ? 8 : 4) != nil else { return nil }
            case 2:
                guard let count = number(from: &rest), let bytes = take(count) else { return nil }
                field.bytes = bytes
            default: return nil
            }
            result.append(field)
        }
        return result
    }
}
