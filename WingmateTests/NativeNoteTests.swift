import AppKit
import Testing
@testable import Wingmate

/// Apple Notes' own checkboxes, both ways (spec J-31).
@MainActor
struct NativeNoteTests {
    private func detail(body: String, text: String) -> NoteDetail {
        NoteDetail(id: "n", name: "T", modified: 0, locked: false, attachments: 0, body: body, text: text)
    }

    @Test func listsBecomeMarkedLines() throws {
        let note = detail(
            body: "<h1>T</h1>\n"
                + "<div>see <a href=\"https://a.hu/\">https://a.hu</a></div>\n<ul>\n"
                + "<li>open <b>b</b><br></li>\n<li>done</li>\n</ul>"
                + "\n<ul class=\"Apple-dash-list\">\n<li>dash</li>\n</ul>\n<ol>\n<li>one</li>\n</ol>\n<div>end</div>",
            text: "T\nsee https://a.hu\nopen b\ndone\ndash\none\nend"
        )
        let prefixes = try #require(NativeNote.prefixes(in: note.body, checks: [false, true, nil, nil]))
        let html = try #require(NativeNote.html(note.body, prefixes: prefixes))
        #expect(NativeNote.text(fromHTML: html).string == "T\nsee https://a.hu\n○ open b\n◉ done\n- dash\n1. one\nend")
    }

    @Test func whatCannotBeWrittenBackStaysReadOnly() {
        #expect(NativeNote.html("<ul><li>a</li><ul><li>b</li></ul></ul>", prefixes: ["○ ", "○ "]) == nil)
        #expect(NativeNote.html("<ul><li>a</li></ul>", prefixes: []) == nil)
        #expect(NativeNote.html("<div><a href=\"https://a.hu\">here</a></div>", prefixes: []) == nil)
        #expect(NativeNote.html("<div><a href=\"https://a.hu/?a=1&b=2\">https://a.hu/?a=1&ampb=2</a></div>", prefixes: []) != nil)
        #expect(NativeNote.html("<div><u>a</u></div>", prefixes: []) == nil)
    }

    @Test func linesBecomeMarkdown() {
        func parts(_ text: String) -> [String]? { NativeNote.markdown(from: RichNoteFormat.plain(text)) }
        #expect(parts("T\na\n○ x\n◉ y\nafter\n\n○ \n- d\n• s\n2. n") == [
            "a\n- [ ] x\n- [x] y", "after\n\n- [ ] &#8203;", "- d", "* s", "2. n"
        ])
        #expect(parts("T\n\n\na") == ["&nbsp;", "&nbsp;", "a"])
        #expect(parts("T\n  a*b_c #d <e>\n-x\n3) y ") == ["&nbsp;&nbsp;a\\*b\\_c \\#d \\<e\\>\n\\-x\n3\\) y"])
        #expect(parts("T\nhttps://a.hu/x_y?a=1&b=2 a_b") == ["https://a.hu/x_y?a=1&b=2 a\\_b"])
        #expect(parts("T") == [])
        let underlined = NSMutableAttributedString(attributedString: RichNoteFormat.plain("T\n○ x"))
        underlined.addAttribute(.underlineStyle, value: 1, range: NSRange(location: 4, length: 1))
        #expect(NativeNote.markdown(from: underlined) == nil)
        #expect(parts("\n○ x") == nil)
        #expect(parts("○ x\na") == nil)
    }

    @Test func stylesBecomeMarkdown() {
        let text = NSMutableAttributedString(attributedString: RichNoteFormat.plain("T\nHead\none two!three"))
        func bold(_ size: CGFloat) -> NSFont { RichNoteFormat.makeFont(size: size, bold: true, italic: false) }
        text.addAttribute(.font, value: bold(18), range: NSRange(location: 2, length: 4))
        text.addAttribute(.font, value: bold(14), range: NSRange(location: 11, length: 4))
        #expect(NativeNote.markdown(from: text) == ["## Head\none **two!**&#8203;three"])
    }

    @Test func theWrittenNoteIsComparedByItsWords() {
        #expect(NativeNote.sameText("1. T\nopen\u{200B}\n\u{A0} one ", asWritten: "1. T\n○ open\n1. one"))
        #expect(!NativeNote.sameText("T\nopen", asWritten: "T\n○ open\n○ lost"))
        #expect(NativeNote.isUnfinished("T\nopen", of: "T\n○ open\n○ lost"))
        #expect(!NativeNote.isUnfinished("T\nopen\nlost", of: "T\n○ open\n○ lost"))
        #expect(!NativeNote.isUnfinished("T\nedited", of: "T\n○ open\n○ lost"))
    }

    // MARK: - Without the shortcut (spec J-33)

    /// What Notes itself gave back for such a note comes back the same after an edit.
    @Test func listsLinksAndUnderlineGoBackAsTheyCame() throws {
        let body = "<div><b><span style=\"font-size: 24px\">T</span></b><br></div>\n<div>a <u>b</u></div>\n"
            + "<ul class=\"Apple-dash-list\">\n<li>one</li>\n<ul class=\"Apple-dash-list\">\n<li>in</li>\n</ul>\n<li>two</li>\n</ul>\n"
            + "<div><br></div>\n<ol>\n<li>n <b>x</b></li>\n<li>m</li>\n</ol>\n<ul>\n<li>dot</li>\n</ul>\n"
            + "<div><u><a href=\"https://example.com/a?b=1&c=2\">words</a></u> after</div>"
        let text = NativeNote.text(fromHTML: try #require(NativeNote.linedHTML(body)))
        #expect(text.string == "T\na b\n- one\n    - in\n- two\n\n1. n x\n2. m\n• dot\nwords after")
        let dash = "<ul class=\"Apple-dash-list\">"
        #expect(NativeNote.listHTML(from: text) == "<div><span style=\"font-size: 24px\"><b>T</b></span></div><div>a <u>b</u></div>"
            + dash + "<li>one</li>" + dash + "<li>in</li></ul><li>two</li></ul><div><br></div>"
            + "<ol><li>n <b>x</b></li><li>m</li></ol><ul><li>dot</li></ul>"
            + "<div><u><a href=\"https://example.com/a?b=1&amp;c=2\">words</a></u> after</div>")
    }

    @Test func whatASaveWouldLoseIsNotWritable() {
        #expect(!NativeNote.isWritable(html: "<div>a</div><table><tr></tr></table>"))
        #expect(!NativeNote.isWritable(html: "<a href=\"applenotes:note/1\">n</a>"))
        #expect(NativeNote.isWritable(html: "<a href=\"https://a.hu\">n</a>"))
        #expect(!NativeNote.mayHaveCheckboxes(html: "<ul class=\"Apple-dash-list\"><li>a</li></ul>"))
        let lists = "<ul><li>a</li><li>b</li></ul><ol><li>c</li></ol>"
        #expect(NativeNote.prefixes(in: lists, checks: [true, false, nil]) == ["◉ ", "○ ", "1. "])
        #expect(NativeNote.prefixes(in: "<ul><li>a</li></ul>", checks: []) == nil)
        // A named link in a note with checkboxes: not through Markdown, which would lose its address.
        let linked = NSMutableAttributedString(attributedString: RichNoteFormat.plain("T\n○ here"))
        linked.addAttribute(.link, value: URL(filePath: "/x"), range: NSRange(location: 4, length: 4))
        #expect(NativeNote.markdown(from: linked) == nil)
    }

    /// Notes' own file: the lines' kinds and ticks, also where one style spans two lines.
    @Test func checkboxesAreReadFromTheNotesFile() throws {
        func field(_ number: Int, _ bytes: [UInt8]) -> [UInt8] { [UInt8(number << 3 | 2), UInt8(bytes.count)] + bytes }
        func run(_ length: Int, _ style: [UInt8]) -> [UInt8] { field(5, [8, UInt8(length)] + field(2, style)) }
        let text = "Tö\nbox\ndone\ndot\ndot\nend"
        let note = field(2, Array(text.utf8)) + run(3, [8, 0]) + run(4, [8, 103] + field(5, field(1, [1, 2]) + [16, 0]))
            + run(5, [8, 103] + field(5, [16, 1])) + run(8, [8, 100]) + run(3, [])
        let parsed = try #require(NoteStoreFile.parse(field(2, field(3, note))))
        #expect(parsed.text == text)
        #expect(parsed.checks == [false, true, nil, nil])
        #expect(NoteStoreFile.parse(Array(field(2, field(3, note)).dropLast(4))) == nil)
        let packed = try (Data(text.utf8) as NSData).compressed(using: .zlib) as Data
        let zipped = Data([0x1F, 0x8B, 8, 0, 0, 0, 0, 0, 0, 0]) + packed + Data(count: 8)
        #expect(NoteStoreFile.unzipped(zipped) == Data(text.utf8))
    }
}
