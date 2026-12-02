import AppKit

/// A view that wants its own cursor over parts of itself in the notch panel, e.g. the
/// calculator's result rows (spec D-37).
@MainActor
protocol PanelCursorProviding: NSView {
    /// The cursor at `point` (in the view's coordinates), or nil for the default.
    func panelCursor(at point: NSPoint) -> NSCursor?
}

/// The one owner of the pointer's look over the notch panels (spec D-35…D-37): over a text field
/// the text cursor, over a view with a cursor of its own that one, anywhere else the arrow.
/// AppKit's own cursor handling in the panel is switched off (cursor rects, cursor updates), and
/// after every mouse event this decision is put back, so nothing else can make the cursor flick
/// between two looks. Each display's panel keeps to itself: only the panel under the pointer
/// sets the cursor, and the one it left puts the arrow back once.
@MainActor
enum PanelCursor {
    /// The panel the pointer was over at the last look, and the cursor set there.
    private static var owner: ObjectIdentifier?
    private static var lastSet: NSCursor?

    static func update(in panel: NSWindow) {
        let location = NSEvent.mouseLocation
        let id = ObjectIdentifier(panel)
        let inside = panel.isVisible && !panel.ignoresMouseEvents && panel.frame.contains(location)
        guard inside else {
            guard owner == id else { return }
            owner = nil
            if let lastSet, lastSet !== NSCursor.arrow { NSCursor.arrow.set() }
            lastSet = nil
            return
        }
        owner = id
        var wanted = cursor(at: location, in: panel) ?? NSCursor.arrow
        // Selecting text by dragging keeps the text cursor beyond the field's edge.
        if NSEvent.pressedMouseButtons & 1 != 0, lastSet === NSCursor.iBeam { wanted = NSCursor.iBeam }
        if NSCursor.current !== wanted || lastSet !== wanted { wanted.set() }
        lastSet = wanted
    }

    /// The cursor the panel's content wants at a screen point; nil for the arrow.
    static func cursor(at screenPoint: NSPoint, in panel: NSWindow) -> NSCursor? {
        guard let content = panel.contentView else { return nil }
        return cursor(in: content, at: panel.convertPoint(fromScreen: screenPoint))
    }

    /// The front-most visible view under `point` (window coordinates) that wants a cursor.
    private static func cursor(in view: NSView, at point: NSPoint) -> NSCursor? {
        guard isShown(view) else { return nil }
        for subview in view.subviews.reversed() {
            if let cursor = cursor(in: subview, at: point) { return cursor }
        }
        let frame = view.convert(view.visibleRect, to: nil)
        guard !frame.isEmpty, frame.contains(point) else { return nil }
        if let provider = view as? PanelCursorProviding {
            return provider.panelCursor(at: view.convert(point, from: nil))
        }
        return isEditableText(view) ? NSCursor.iBeam : nil
    }

    /// Hidden or see-through views (a page fading out, a tab kept behind) want nothing.
    private static func isShown(_ view: NSView) -> Bool {
        !view.isHidden && view.alphaValue > 0.01 && (view.layer?.opacity ?? 1) > 0.01
    }

    static func isEditableText(_ view: NSView) -> Bool {
        if let field = view as? NSTextField { return field.isEditable || field.isSelectable && field.currentEditor() != nil }
        if let text = view as? NSTextView { return text.isEditable }
        return false
    }
}
