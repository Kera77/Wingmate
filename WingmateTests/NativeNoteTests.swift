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
        let answer = "other note\n=====WINGMATE=====\nsee https://a.hu\n\t◦\topen b"
            + "\n\t✓\tdone\n\t⁃\tdash\n\t1.\tone\nend\n=====WINGMATE====="
        let html = try #require(NativeNote.html(of: note, answer: answer))
        #expect(NativeNote.text(fromHTML: html).string == "T\nsee https://a.hu\n○ open b\n◉ done\n- dash\n1. one\nend")
        // Another note of the same title is not taken for it.
        #expect(NativeNote.html(of: note, answer: "\t◦\tsomething else\n=====WINGMATE=====") == nil)
    }

    @Test func whatCannotBeWrittenBackStaysReadOnly() {
        #expect(NativeNote.html("<ul><li>a</li><ul><li>b</li></ul></ul>", prefixes: ["○ ", "○ "]) == nil)
        #expect(NativeNote.html("<ul><li>a</li></ul>", prefixes: []) == nil)
        #expect(NativeNote.canBeEdited(html: "<ul>\n<li>a</li>\n</ul>"))
        #expect(!NativeNote.canBeEdited(html: "<ul><li>a</li></ul><table><tr></tr></table>"))
        #expect(NativeNote.html("<div><a href=\"https://a.hu\">here</a></div>", prefixes: []) == nil)
        #expect(NativeNote.html("<div><a href=\"https://a.hu/?a=1&b=2\">https://a.hu/?a=1&ampb=2</a></div>", prefixes: []) != nil)
        #expect(NativeNote.html(of: detail(body: "<div>T</div><div><u>a</u></div>", text: "T\na"), answer: "a") == nil)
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
}
