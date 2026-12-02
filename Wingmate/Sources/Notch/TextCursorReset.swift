import AppKit

/// Over a text field the text cursor, anywhere else the arrow, without flicker (spec D-35, D-36).
/// The notch panel does not activate the app, so AppKit does not always put the arrow back when
/// the pointer leaves a field. Whether the pointer is over a field is decided from the fields'
/// frames: SwiftUI's hit test often answers with its own hosting view over a field, and setting
/// the arrow there made the cursor flick between the arrow and the I-beam.
@MainActor
enum TextCursorReset {
    /// The pointer was over the panel at the last move.
    private static var wasInside = false

    static func update(in panel: NSWindow) {
        let location = NSEvent.mouseLocation
        let inside = panel.isVisible && panel.frame.contains(location)
        defer { wasInside = inside }
        guard inside || wasInside else { return }
        let overText = inside && isOverText(at: location, in: panel)
        if overText {
            if NSCursor.current != NSCursor.iBeam { NSCursor.iBeam.set() }
        } else if NSCursor.current == NSCursor.iBeam {
            NSCursor.arrow.set()
        }
    }

    private static func isOverText(at screenPoint: NSPoint, in panel: NSWindow) -> Bool {
        guard let content = panel.contentView else { return false }
        let point = panel.convertPoint(fromScreen: screenPoint)
        return containsField(content, at: point)
    }

    /// An editable, visible text view or field whose frame (in window coordinates) holds `point`.
    private static func containsField(_ view: NSView, at point: NSPoint) -> Bool {
        guard !view.isHidden, view.alphaValue > 0 else { return false }
        if isEditableText(view) {
            let frame = view.convert(view.visibleRect, to: nil)
            return !frame.isEmpty && frame.contains(point)
        }
        return view.subviews.contains { containsField($0, at: point) }
    }

    static func isEditableText(_ view: NSView) -> Bool {
        if let field = view as? NSTextField { return field.isEditable || field.isSelectable && field.currentEditor() != nil }
        if let text = view as? NSTextView { return text.isEditable }
        return false
    }
}
