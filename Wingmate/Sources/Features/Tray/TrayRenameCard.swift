import AppKit
import SwiftUI

/// Renaming a tray file: its icon rises to the middle over the blurred files, the whole name
/// below it with only the name selected, as in Finder (spec FT-30).
struct TrayRenameCard: View {
    @Bindable var actions: TrayFileActions
    let url: URL
    let space: Namespace.ID

    var body: some View {
        ZStack {
            // A click beside the card keeps the old name.
            Color.black.opacity(0.2)
                .contentShape(Rectangle())
                .onTapGesture { actions.cancel() }
                .transition(.opacity)
            VStack(spacing: 10) {
                Image(nsImage: TrayIcons.icon(for: url)).resizable().scaledToFit()
                    .frame(width: 64, height: 64)
                    .matchedGeometryEffect(id: url, in: space)
                TrayRenameField(
                    text: $actions.draft, selected: Self.nameLength(of: url),
                    submit: { actions.submit() }, cancel: { actions.cancel() }
                )
                .frame(width: 260)
                .padding(.horizontal, 6)
                .padding(.vertical, 4)
                .background(RoundedRectangle(cornerRadius: AppleStyle.corner(6), style: .continuous).fill(Color.white.level(0.12)))
                .transition(.opacity)
            }
            .padding(16)
        }
    }

    /// The part of the name selected at first: all but the extension (spec FT-30).
    static func nameLength(of url: URL) -> Int {
        let whole = url.lastPathComponent as NSString
        guard !url.hasDirectoryPath, !url.pathExtension.isEmpty else { return whole.length }
        return whole.length - (url.pathExtension as NSString).length - 1
    }
}

/// A wrapping AppKit field: it takes the keyboard at once and selects up to the extension (spec FT-30).
private struct TrayRenameField: NSViewRepresentable {
    @Binding var text: String
    let selected: Int
    let submit: () -> Void
    let cancel: () -> Void

    func makeNSView(context: Context) -> NSTextField {
        let field = NSTextField(string: text)
        field.isBordered = false
        field.drawsBackground = false
        field.focusRingType = .none
        field.font = .systemFont(ofSize: 13, weight: .medium)
        field.textColor = .white
        field.alignment = .center
        field.usesSingleLineMode = false
        field.cell?.wraps = true
        field.cell?.isScrollable = false
        field.lineBreakMode = .byCharWrapping
        field.maximumNumberOfLines = 0
        field.delegate = context.coordinator
        let selected = selected
        DispatchQueue.main.async { [weak field] in
            guard let field, let window = field.window else { return }
            window.makeKey()
            window.makeFirstResponder(field)
            field.currentEditor()?.selectedRange = NSRange(location: 0, length: min(selected, (field.stringValue as NSString).length))
        }
        return field
    }

    func updateNSView(_ field: NSTextField, context: Context) {
        context.coordinator.parent = self
        if field.stringValue != text { field.stringValue = text }
    }

    /// As tall as the whole name needs, so it always fits.
    func sizeThatFits(_ proposal: ProposedViewSize, nsView: NSTextField, context: Context) -> CGSize? {
        let width = proposal.width ?? 260
        let bounds = NSRect(x: 0, y: 0, width: width, height: .greatestFiniteMagnitude)
        return CGSize(width: width, height: ceil(nsView.cell?.cellSize(forBounds: bounds).height ?? 18))
    }

    func makeCoordinator() -> Coordinator { Coordinator(parent: self) }

    @MainActor
    final class Coordinator: NSObject, NSTextFieldDelegate {
        var parent: TrayRenameField
        private var finished = false

        init(parent: TrayRenameField) { self.parent = parent }

        func controlTextDidChange(_ notification: Notification) {
            parent.text = (notification.object as? NSTextField)?.stringValue ?? parent.text
        }

        /// Enter saves, Esc cancels.
        func control(_ control: NSControl, textView: NSTextView, doCommandBy selector: Selector) -> Bool {
            if selector == #selector(NSResponder.insertNewline(_:)) {
                finish(parent.submit)
                return true
            }
            if selector == #selector(NSResponder.cancelOperation(_:)) {
                finish(parent.cancel)
                return true
            }
            return false
        }

        /// Clicking elsewhere keeps the old name.
        func controlTextDidEndEditing(_ notification: Notification) { finish(parent.cancel) }

        private func finish(_ action: () -> Void) {
            guard !finished else { return }
            finished = true
            action()
        }
    }
}
