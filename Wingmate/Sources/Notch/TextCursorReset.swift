import AppKit

/// The text cursor of a field does not stay once the pointer has left it (spec D-35). The notch
/// panel does not activate the app, so AppKit does not always put the arrow back when the pointer
/// leaves a text field's cursor rect: on every pointer move over the panel, or the first one out
/// of it, an I-beam not over a text field becomes the arrow again.
@MainActor
enum TextCursorReset {
    /// The pointer was over the panel at the last move.
    private static var wasInside = false

    static func update(in panel: NSWindow) {
        let location = NSEvent.mouseLocation
        let inside = panel.isVisible && panel.frame.contains(location)
        defer { wasInside = inside }
        guard inside || wasInside, NSCursor.current == NSCursor.iBeam else { return }
        if inside, isOverText(at: location, in: panel) { return }
        NSCursor.arrow.set()
    }

    private static func isOverText(at screenPoint: NSPoint, in panel: NSWindow) -> Bool {
        guard let content = panel.contentView else { return false }
        let point = content.convert(panel.convertPoint(fromScreen: screenPoint), from: nil)
        var view = content.hitTest(content.superview.map { content.convert(point, to: $0) } ?? point)
        while let current = view {
            if current is NSText || current is NSTextField || current is NSTextView { return true }
            view = current.superview
        }
        return false
    }
}
