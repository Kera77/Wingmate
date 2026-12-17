import AppKit
import SwiftUI

/// Gives the formatting toolbar access to the editor's text view.
@MainActor
@Observable
final class RichNoteController {
    @ObservationIgnored weak var textView: NSTextView?

    func toggle(_ style: RichNoteFormat.InlineStyle) {
        guard let textView else { return }
        textView.window?.makeFirstResponder(textView)
        RichNoteFormat.toggle(style, in: textView)
    }

    /// Turns the selected lines into to-do items and back (spec J-12).
    func toggleChecklist() {
        guard let textView else { return }
        textView.window?.makeFirstResponder(textView)
        Checklist.toggleList(in: textView)
    }

    func apply(_ style: RichNoteFormat.ParagraphStyle) {
        guard let textView else { return }
        textView.window?.makeFirstResponder(textView)
        RichNoteFormat.apply(style, in: textView)
    }
}

/// Text view with Apple Notes' formatting shortcuts (spec J-11).
final class RichNoteTextView: EditingTextView, PanelCursorProviding {
    /// ⇧⌘ with these keys sets the paragraph style.
    private static let paragraphKeys: [String: RichNoteFormat.ParagraphStyle] = [
        "t": .title, "h": .heading, "j": .subheading, "b": .body
    ]

    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        guard event.type == .keyDown, window?.firstResponder === self, isEditable else {
            return super.performKeyEquivalent(with: event)
        }
        let modifiers = event.modifierFlags.intersection([.command, .shift, .option, .control])
        let key = event.charactersIgnoringModifiers?.lowercased() ?? ""
        if modifiers == [.command, .shift], let style = Self.paragraphKeys[key] {
            RichNoteFormat.apply(style, in: self)
            return true
        }
        switch (modifiers, key) {
        case (.command, "b"): RichNoteFormat.toggle(.bold, in: self)
        case (.command, "i"): RichNoteFormat.toggle(.italic, in: self)
        case (.command, "u"): RichNoteFormat.toggle(.underline, in: self)
        case ([.command, .shift], "x"): RichNoteFormat.toggle(.strikethrough, in: self)
        case ([.command, .shift], "l"): Checklist.toggleList(in: self)
        default: return super.performKeyEquivalent(with: event)
        }
        return true
    }

    /// The arrow over a circle to click and over a read-only note (spec J-29, J-30).
    func panelCursor(at point: NSPoint) -> NSCursor? {
        isReadOnly || isEditable && Checklist.markerLine(at: point, in: self) != nil ? .arrow : .iBeam
    }

    /// Outside the notch (the menu bar's panel) the text view sets its own cursor first.
    override func mouseMoved(with event: NSEvent) {
        super.mouseMoved(with: event)
        guard !(window is NotchPanel), panelCursor(at: convert(event.locationInWindow, from: nil)) === NSCursor.arrow else { return }
        NSCursor.arrow.set()
    }

    /// A click on an item's circle checks or unchecks it (spec J-12).
    override func mouseDown(with event: NSEvent) {
        let point = convert(event.locationInWindow, from: nil)
        if isEditable, let line = Checklist.markerLine(at: point, in: self) {
            Checklist.toggleItem(onLine: line, in: self)
            return
        }
        super.mouseDown(with: event)
    }

    override func insertNewline(_ sender: Any?) {
        if isEditable, Checklist.handleReturn(in: self) { return }
        super.insertNewline(sender)
    }
}

/// Formatted note editor for SwiftUI.
struct RichNoteEditor: NSViewRepresentable {
    @Binding var content: NSAttributedString
    var isEditable = true
    var isReadOnly = false
    var placeholder: String?
    var caretColor: NSColor = .white
    /// The first line is typed as a title, the next ones as body text (spec J-17).
    var titlesFirstLine = false
    var verticalInset: CGFloat = 8
    let controller: RichNoteController

    func makeCoordinator() -> Coordinator {
        Coordinator(content: $content)
    }

    func makeNSView(context: Context) -> NSScrollView {
        let textView = RichNoteTextView(usingTextLayoutManager: false)
        textView.configurePlainText(font: .systemFont(ofSize: RichNoteFormat.bodySize), caretColor: caretColor, lineSpacing: 4)
        textView.isRichText = true
        textView.importsGraphics = false
        textView.textContainerInset = NSSize(width: 6, height: verticalInset)
        textView.textContainer?.widthTracksTextView = true
        textView.placeholder = placeholder
        textView.isEditable = isEditable
        textView.isReadOnly = isReadOnly
        // The text comes last and only what shows is laid out at first: a long note held the opening up (spec D-76).
        textView.layoutManager?.allowsNonContiguousLayout = true
        let scrollView = textView.embedInScrollView()
        textView.textStorage?.setAttributedString(content)
        context.coordinator.shown = content
        textView.typingAttributes = RichNoteFormat.baseAttributes
        textView.delegate = context.coordinator
        controller.textView = textView
        return scrollView
    }

    func updateNSView(_ scrollView: NSScrollView, context: Context) {
        context.coordinator.content = $content
        context.coordinator.titlesFirstLine = titlesFirstLine
        guard let textView = scrollView.documentView as? RichNoteTextView else { return }
        controller.textView = textView
        if textView.isEditable != isEditable { textView.isEditable = isEditable }
        textView.isReadOnly = isReadOnly
        if textView.placeholder != placeholder {
            textView.placeholder = placeholder
            textView.needsDisplay = true
        }
        // Another editor or a reload changed the text. Not compared with the text view's own text: it swaps
        // the font of emoji, so that never equals the note and the text was put back all the time (spec J-29).
        if context.coordinator.shown?.isEqual(to: content) != true {
            context.coordinator.shown = content
            let selection = textView.selectedRange()
            textView.textStorage?.setAttributedString(content)
            // An empty text has no style of its own: not the previous note's title (spec J-24).
            if content.length == 0 { textView.typingAttributes = RichNoteFormat.baseAttributes }
            textView.setSelectedRange(NSRange(location: min(selection.location, content.length), length: 0))
            textView.needsDisplay = true
        }
        context.coordinator.setTypingStyle(textView)
    }

    @MainActor
    final class Coordinator: NSObject, NSTextViewDelegate {
        var content: Binding<NSAttributedString>
        var titlesFirstLine = false
        /// What the text view shows, as it was given or typed.
        var shown: NSAttributedString?

        init(content: Binding<NSAttributedString>) {
            self.content = content
        }

        func textViewDidChangeSelection(_ notification: Notification) {
            guard let textView = notification.object as? NSTextView else { return }
            setTypingStyle(textView)
        }

        /// In an empty first line the title is typed; in an empty line after it, body text (spec J-17).
        func setTypingStyle(_ textView: NSTextView) {
            guard titlesFirstLine, textView.selectedRange().length == 0 else { return }
            let string = textView.string as NSString
            let caret = min(textView.selectedRange().location, string.length)
            let line = string.paragraphRange(for: NSRange(location: caret, length: 0))
            let lineIsEmpty = line.length == 0 || string.substring(with: line).trimmingCharacters(in: .newlines).isEmpty
            guard lineIsEmpty else { return }
            let isFirst = line.location == 0
            let size = (textView.typingAttributes[.font] as? NSFont)?.pointSize ?? RichNoteFormat.bodySize
            if isFirst, size != RichNoteFormat.ParagraphStyle.title.size {
                let title = RichNoteFormat.ParagraphStyle.title.size
                textView.typingAttributes[.font] = RichNoteFormat.makeFont(size: title, bold: true, italic: false)
            } else if !isFirst, string.paragraphRange(for: NSRange(location: line.location - 1, length: 0)).location == 0,
                      size == RichNoteFormat.ParagraphStyle.title.size {
                textView.typingAttributes[.font] = RichNoteFormat.makeFont(size: RichNoteFormat.bodySize, bold: false, italic: false)
            }
        }

        func textDidChange(_ notification: Notification) {
            guard let textView = notification.object as? NSTextView else { return }
            // Typing may have made or unmade a to-do item: colour the circles again.
            if let storage = textView.textStorage {
                storage.beginEditing()
                Checklist.restyle(storage)
                if titlesFirstLine { RichNoteFormat.styleFirstLineAsTitle(storage) }
                storage.endEditing()
            }
            setTypingStyle(textView)
            let typed = NSAttributedString(attributedString: textView.attributedString())
            shown = typed
            content.wrappedValue = typed
        }
    }
}

/// Formatting bar above the editor: paragraph style menu and B, I, U, S (spec J-10).
struct RichNoteToolbar: View {
    let controller: RichNoteController
    let isEnabled: Bool
    @State private var anchor = MenuAnchor()

    var body: some View {
        HStack(spacing: 2) {
            // The same button as the others: a Menu draws a larger, squarer highlight of its own (spec J-28).
            button("Aa", font: .notch(size: 13, weight: .semibold), help: "Title ⇧⌘T · Heading ⇧⌘H · Subheading ⇧⌘J · Body ⇧⌘B") {
                let menu = ClosureMenu()
                for style in RichNoteFormat.ParagraphStyle.allCases { menu.add(style.name) { controller.apply(style) } }
                menu.popUp(below: anchor.view)
            }
            .background(MenuAnchorView(anchor: anchor))

            Rectangle().fill(Color.white.level(0.15)).frame(width: 1, height: 12)
            button("B", font: .notch(size: 13, weight: .bold), help: "Bold ⌘B") { controller.toggle(.bold) }
            button("I", font: .notch(size: 13).italic(), help: "Italic ⌘I") { controller.toggle(.italic) }
            button("U", font: .notch(size: 13), underline: true, help: "Underline ⌘U") { controller.toggle(.underline) }
            button("S", font: .notch(size: 13), strikethrough: true, help: "Strikethrough ⇧⌘X") { controller.toggle(.strikethrough) }
            Rectangle().fill(Color.white.level(0.15)).frame(width: 1, height: 12)
            Button {
                controller.toggleChecklist()
            } label: {
                Image(systemName: "checklist")
                    .font(.notch(size: 12, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 28, height: 18)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.notch)
            .help("To-do list ⇧⌘L · click a circle to check it off")
            .accessibilityLabel("To-do list ⇧⌘L · click a circle to check it off")
        }
        // As round as the bar itself, two points inside it (spec J-27).
        .notchHover(.capsule)
        .padding(2)
        .background(Capsule(style: .continuous).fill(Color.white.level(0.1)))
        .disabled(!isEnabled)
        .opacity(isEnabled ? 1 : 0.4)
    }

    private func button(
        _ title: String, font: Font, underline: Bool = false, strikethrough: Bool = false,
        help: String, action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Text(title)
                .font(font)
                .underline(underline)
                .strikethrough(strikethrough)
                .foregroundStyle(.white)
                .frame(width: 28, height: 18)
                .contentShape(Rectangle())
        }
        .buttonStyle(.notch)
        .help(help)
    }
}
