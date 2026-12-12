import AppKit

/// Lists, links and underlined text of Apple Notes edited here and written back as Notes' own, without
/// the helper shortcut (spec J-33): only checkboxes need that.
extension NativeNote {
    /// A list in a list is indented by this much in the editor.
    private static let indent = "    "

    /// Nothing in it that a save would lose: no table, picture or attachment, no link inside Notes.
    static func isWritable(html body: String) -> Bool {
        guard !body.contains(/(?i)<(table|img|object|iframe)\b/) else { return false }
        return body.matches(of: /(?i)<a\b[^>]*href="([^"]*)"/).allSatisfy { $0.1.contains(/(?i)^(https?|mailto|tel):/) }
    }

    /// Plain bullets may be checkboxes: the HTML shows both alike. Dashes and numbers never are.
    static func mayHaveCheckboxes(html body: String) -> Bool { body.contains(/(?i)<ul>/) }

    /// What each list item's line starts with, its list's depth included.
    /// - Parameter checks: for each item nil, or whether the checkbox is ticked; nil when their number differs.
    static func prefixes(in body: String, checks: [Bool?]? = nil) -> [String]? {
        var lists: [(marker: String?, count: Int)] = []
        var result: [String] = []
        for tag in body.matches(of: /(?i)<(\/?)(ul|ol|li)\b([^>]*)>/) {
            switch (tag.1.isEmpty, tag.2.lowercased()) {
            case (true, "li"):
                guard let list = lists.indices.last, checks.map({ result.count < $0.count }) ?? true else { return nil }
                lists[list].count += 1
                let check = checks?[result.count]
                let box = check.flatMap { $0 }.map { $0 ? Checklist.donePrefix : Checklist.openPrefix }
                result.append(String(repeating: indent, count: list) + (box ?? lists[list].marker ?? "\(lists[list].count). "))
            case (false, "li"): break
            case (true, let kind): lists.append((kind == "ol" ? nil : tag.3.contains("dash") ? "- " : "• ", 0))
            default: _ = lists.popLast()
            }
        }
        return checks.map { $0.count == result.count } ?? true ? result : nil
    }

    /// The note's HTML with its bullets, dashes and numbers as lines; for a note without checkboxes.
    static func linedHTML(_ body: String) -> String? {
        guard isWritable(html: body), let prefixes = prefixes(in: body) else { return nil }
        return lined(body, prefixes: prefixes)
    }

    /// The editor's text as HTML, its marked lines as real lists again.
    @MainActor
    static func listHTML(from text: NSAttributedString) -> String {
        var result = ""
        /// The tags that end the lists now open.
        var open: [(start: String, end: String)] = []
        func close(to depth: Int) {
            while open.count > depth { result += open.removeLast().end }
        }
        for (index, line) in Checklist.lines(of: text).enumerated() {
            let spaces = line.string.prefix { $0 == " " }.count
            let depth = spaces / indent.count + 1
            let marker = prefix(of: String(line.string.dropFirst(spaces)))
            // The first line is the title; a deeper item only stands in an open list.
            guard index > 0, !marker.isEmpty, marker.first != "○", marker.first != "◉",
                  spaces.isMultiple(of: indent.count), depth <= open.count + 1
            else {
                close(to: 0)
                result += RichNoteFormat.html(from: line)
                continue
            }
            let list = switch marker.first {
            case "•": (start: "<ul>", end: "</ul>")
            case "-": (start: "<ul class=\"Apple-dash-list\">", end: "</ul>")
            default: (start: "<ol>", end: "</ol>")
            }
            close(to: depth)
            if open.count == depth, open[depth - 1].start != list.start { close(to: depth - 1) }
            if open.count < depth {
                open.append(list)
                result += list.start
            }
            let from = spaces + marker.utf16.count
            let content = line.attributedSubstring(from: NSRange(location: from, length: line.length - from))
            result += "<li>" + RichNoteFormat.html(from: content).dropFirst("<div>".count).dropLast("</div>".count) + "</li>"
        }
        close(to: 0)
        return result
    }
}

extension NotesBridge {
    func checks(of detail: NoteDetail) async -> [Bool?]? {
        for attempt in 0..<3 {
            // Notes writes its file a moment after the note changed.
            if attempt > 0 { try? await Task.sleep(for: .seconds(1)) }
            if let checks = (try? await onQueue { NoteStoreFile.checks(of: detail) }) ?? nil { return checks }
            guard await canReadNotesFile() else { return nil }
        }
        return nil
    }

    func canReadNotesFile() async -> Bool {
        (try? await onQueue { NoteStoreFile.isReadable }) ?? false
    }
}
