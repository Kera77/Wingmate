import AppKit

/// A note with Apple Notes' own checkboxes and lists, both ways (spec J-31): its HTML plus the body
/// text of Shortcuts, which shows the boxes, becomes the editor's lines; those become Markdown,
/// which Notes turns into real checkboxes again.
enum NativeNote {
    static let separator = "=====WINGMATE====="
    private static let marker = #"(?m)^\t*(◦|✓|•|⁃|\d+\.)(?:\t|$)"#
    private static let numbered = #"^\d+\. "#

    // MARK: - From Notes

    /// The note's HTML with each list item as a line starting with its marker; nil when it has
    /// something that could not be written back.
    /// - Parameter answer: what the helper shortcut read: the bodies of the notes with this title.
    static func html(of detail: NoteDetail, answer: String) -> String? {
        let body = detail.text.split(separator: "\n", maxSplits: 1, omittingEmptySubsequences: false).dropFirst().joined()
        let found = answer.components(separatedBy: separator).first {
            comparable($0.replacingOccurrences(of: marker, with: "", options: .regularExpression)) == comparable(body)
        }
        guard let found else { return nil }
        let prefixes = matches(marker, in: found).map { text in
            switch text.trimmingCharacters(in: .whitespacesAndNewlines) {
            case "◦": Checklist.openPrefix
            case "✓": Checklist.donePrefix
            case "•": "• "
            case "⁃": "- "
            case let number: number + " "
            }
        }
        return html(detail.body, prefixes: prefixes)
    }

    /// The editor's text of that HTML. Its hard spaces kept the indents and the space after an empty box.
    @MainActor
    static func text(fromHTML html: String) -> NSAttributedString {
        let text = NSMutableAttributedString(attributedString: RichNoteFormat.attributed(fromHTML: html))
        text.mutableString.replaceOccurrences(of: "\u{A0}", with: " ", range: NSRange(location: 0, length: text.length))
        return text
    }

    /// Nothing in it but what the helper can write back.
    static func canBeEdited(html body: String) -> Bool {
        html(body, prefixes: matches(#"(?i)<li[\s>]"#, in: body).map { _ in "- " }) != nil
    }

    static func html(_ html: String, prefixes: [String]) -> String? {
        guard !html.contains(/<u[ >]/) else { return nil }
        // A list in a list has no line form here.
        var depth = 0
        for tag in matches(#"(?i)</?(ul|ol)\b"#, in: html) {
            depth += tag.hasPrefix("</") ? -1 : 1
            if depth > 1 { return nil }
        }
        let pieces = replacing(#"(?i)<li[^>]*>\s*"#, in: html, with: "\u{0}").components(separatedBy: "\u{0}")
        guard pieces.count == prefixes.count + 1 else { return nil }
        var result = pieces[0]
        for (prefix, piece) in zip(prefixes, pieces.dropFirst()) {
            result += "<div>" + prefix.replacingOccurrences(of: " ", with: "\u{A0}") + piece
        }
        result = replacing(#"(?i)\s*</li>\s*"#, in: result, with: "</div>")
        result = replacing(#"(?i)</?(ul|ol)[^>]*>"#, in: result, with: "")
        // Notes makes a link of a bare address by itself, so only its text is kept.
        for link in result.matches(of: /<a href="([^"]*)"[^>]*>(.*?)<\/a>/).reversed() where address(link.1) == address(link.2) {
            result.replaceSubrange(link.range, with: link.2)
        }
        // The importer would show a subheading as small bold text.
        result = replacing(#"(?i)<h3[^>]*>"#, in: result, with: #"<div><b><span style="font-size: 16px">"#)
        result = replacing(#"(?i)</h3>"#, in: result, with: "</span></b></div>")
        result = result.replacingOccurrences(of: "\u{200B}", with: "")
        return NoteHTML.isRich(html: result) ? nil : result
    }

    /// The same words, whatever Notes did to the spaces and list markers.
    static func sameText(_ text: String, asWritten lines: String) -> Bool {
        comparable(text) == comparable(withoutMarkers(lines))
    }

    /// Notes writes "&amp;" in the text of a link without its semicolon, and not at all in its address.
    private static func address(_ text: Substring) -> String {
        let plain = replacing("&amp;?", in: String(text), with: "&")
        return replacing(#"^(mailto:|https?://)|/$"#, in: plain, with: "")
    }

    /// What a write that stopped halfway left: the title and maybe some of the lines.
    static func isUnfinished(_ text: String, of lines: String) -> Bool {
        !sameText(text, asWritten: lines) && comparable(withoutMarkers(lines)).hasPrefix(comparable(text))
    }

    private static func withoutMarkers(_ lines: String) -> String {
        let all = lines.components(separatedBy: "\n")
        return (all.prefix(1) + all.dropFirst().map { String($0.dropFirst(prefix(of: $0).count)) }).joined()
    }

    private static func comparable(_ text: String) -> String {
        String(String.UnicodeScalarView(text.unicodeScalars.filter { !$0.properties.isWhitespace && $0 != "\u{200B}" }))
    }

    // MARK: - To Notes

    static func hasCheckboxes(_ text: String) -> Bool {
        // The first line is the title, never an item in Notes.
        text.components(separatedBy: "\n").dropFirst().contains { Checklist.state(ofLine: $0) != nil }
    }

    /// The marker a list line starts with, or "".
    private static func prefix(of line: String) -> String {
        let signs = [Checklist.openPrefix, Checklist.donePrefix, "• ", "- "]
        if let found = signs.first(where: { line.hasPrefix($0) || line == $0.dropLast() }) {
            return line.count < found.count ? String(found.dropLast()) : found
        }
        return line.range(of: numbered, options: .regularExpression).map { String(line[$0]) } ?? ""
    }

    private static func markdownMarker(_ prefix: String) -> String? {
        switch prefix.first {
        case nil: nil
        case "○": "- [ ] "
        case "◉": "- [x] "
        case "•": "* "
        case "-": "- "
        default: prefix
        }
    }

    /// Everything under the title as Markdown. In pieces, as a line right after a list would join the
    /// list. Nil without a title line to find the note by, or with underlined text, which Markdown has not.
    @MainActor
    static func markdown(from text: NSAttributedString) -> [String]? {
        let lines = Checklist.lines(of: text)
        guard let title = lines.first?.string, !title.trimmingCharacters(in: .whitespaces).isEmpty, Checklist.state(ofLine: title) == nil
        else { return nil }
        var isUnderlined = false
        text.enumerateAttribute(.underlineStyle, in: NSRange(location: 0, length: text.length)) { value, _, _ in
            if (value as? Int ?? 0) != 0 { isUnderlined = true }
        }
        guard !isUnderlined else { return nil }
        var parts: [String] = []
        var piece: [String] = []
        /// The kind of list the line before is in; nil after text or an empty line.
        var list: String?
        for line in lines.dropFirst() {
            if line.string.trimmingCharacters(in: .whitespaces).isEmpty {
                // Notes drops empty lines before the first text.
                if piece.isEmpty, parts.allSatisfy({ $0 == "&nbsp;" }) { parts.append("&nbsp;") } else { piece.append("") }
                list = nil
                continue
            }
            let prefix = prefix(of: line.string)
            let marker = markdownMarker(prefix)
            let kind = marker.map { $0.first?.isNumber == true ? "1." : $0.hasPrefix("- [") ? "☐" : $0 }
            if let list, list != kind {
                parts.append(piece.joined(separator: "\n"))
                piece = []
            }
            list = kind
            let rest = line.attributedSubstring(from: NSRange(location: prefix.utf16.count, length: line.length - prefix.utf16.count))
            if let marker {
                piece.append(marker + (rest.string.trimmingCharacters(in: .whitespaces).isEmpty ? "&#8203;" : inline(rest)))
            } else {
                let size = (line.attribute(.font, at: 0, effectiveRange: nil) as? NSFont)?.pointSize ?? 0
                let level = size >= 21 ? 1 : size >= 17 ? 2 : size >= 15 ? 3 : 0
                piece.append(level > 0 ? String(repeating: "#", count: level) + " " + inline(line, heading: true) : inline(line))
            }
        }
        if !piece.isEmpty { parts.append(piece.joined(separator: "\n")) }
        return parts
    }

    /// One line's text with bold, strikethrough and italic, every sign of Markdown escaped.
    private static func inline(_ line: NSAttributedString, heading: Bool = false) -> String {
        var pieces: [(text: String, styles: [String])] = []
        line.enumerateAttributes(in: NSRange(location: 0, length: line.length)) { attributes, range, _ in
            let traits = (attributes[.font] as? NSFont)?.fontDescriptor.symbolicTraits ?? []
            var styles: [String] = []
            if traits.contains(.bold), !heading { styles.append("**") }
            if (attributes[.strikethroughStyle] as? Int ?? 0) != 0 { styles.append("~~") }
            if traits.contains(.italic) { styles.append("*") }
            let text = (line.string as NSString).substring(with: range)
            // Spaces at the edge of a style would keep Markdown from seeing it: they stand outside.
            let core = text.trimmingCharacters(in: .whitespaces)
            guard !core.isEmpty, let found = text.range(of: core) else { return pieces.append((text, [])) }
            pieces += [(String(text[..<found.lowerBound]), []), (core, styles), (String(text[found.upperBound...]), [])]
        }
        var result = ""
        var last: Character = " "
        var open: [String] = []
        for piece in pieces where !piece.text.isEmpty {
            if piece.styles != open {
                // Next to a letter or another style the signs need something invisible between them.
                let touching = !last.isWhitespace && piece.text.first?.isWhitespace == false
                result += open.reversed().joined() + (touching ? "&#8203;" : "") + piece.styles.joined()
                open = piece.styles
            }
            result += escaped(piece.text)
            last = piece.text.last ?? " "
        }
        result += open.reversed().joined()
        return escapedStart(result)
    }

    /// Web addresses stay as they are: Notes makes a link of them with the escapes in it.
    private static func escaped(_ text: String) -> String {
        replacing(#"(https?://[^\s<]+)|([\\`*_\[\]<>#&~|])"#, in: text, with: "$1\u{0}$2")
            .replacingOccurrences(of: #"\x00([\\`*_\[\]<>#&~|])"#, with: #"\\$1"#, options: .regularExpression)
            .replacingOccurrences(of: "\u{0}", with: "")
    }

    /// Leading spaces kept, and a line that only looks like a list kept a line.
    private static func escapedStart(_ line: String) -> String {
        let spaces = line.prefix { $0.isWhitespace }
        var rest = String(line.dropFirst(spaces.count))
        while rest.last?.isWhitespace == true { rest.removeLast() }
        rest = replacing(#"^([+=-])"#, in: rest, with: #"\\$1"#)
        rest = replacing(#"^(\d+)([.)])"#, in: rest, with: #"$1\\$2"#)
        return String(repeating: "&nbsp;", count: spaces.count) + rest
    }

    private static func replacing(_ pattern: String, in text: String, with template: String) -> String {
        text.replacingOccurrences(of: pattern, with: template, options: .regularExpression)
    }

    private static func matches(_ pattern: String, in text: String) -> [String] {
        guard let expression = try? NSRegularExpression(pattern: pattern) else { return [] }
        return expression.matches(in: text, range: NSRange(text.startIndex..., in: text)).compactMap {
            Range($0.range, in: text).map { String(text[$0]) }
        }
    }
}
