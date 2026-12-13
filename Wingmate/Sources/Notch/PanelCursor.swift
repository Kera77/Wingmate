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
    private static var lastSetAt = Date.distantPast
    /// Kept while the mouse button is down, wherever the pointer goes: a column being resized (spec FT-51).
    static var held: NSCursor?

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
        let arrived = owner != id
        owner = id
        var wanted = cursor(at: location, in: panel) ?? NSCursor.arrow
        // Selecting text by dragging keeps the text cursor beyond the field's edge.
        if NSEvent.pressedMouseButtons & 1 != 0, lastSet === NSCursor.iBeam { wanted = NSCursor.iBeam }
        if NSEvent.pressedMouseButtons & 1 != 0, let held { wanted = held }
        // A set while another app had the pointer may be lost, though it counts as current (spec D-59): so
        // again every half second, but not on every event: with a customised pointer (Accessibility) each
        // set redraws it, which took a third of the main thread and stalled the notch (spec RF-24).
        let now = Date()
        guard arrived || wanted !== lastSet || now.timeIntervalSince(lastSetAt) > 0.5 else { return }
        wanted.set()
        lastSet = wanted
        lastSetAt = now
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
        // A focused field's editor is as wide as its text; the field it sits in decides instead.
        if let text = view as? NSTextView, text.isFieldEditor { return nil }
        let frame = clippedFrame(of: view)
        guard !frame.isEmpty, frame.contains(point) else { return nil }
        if let provider = view as? PanelCursorProviding {
            return provider.panelCursor(at: view.convert(point, from: nil))
        }
        return isEditableText(view) ? NSCursor.iBeam : nil
    }

    /// The part of the view really on screen (window coordinates): its bounds cut by every
    /// ancestor that clips, as a text view may reach far past the field showing it. The others are
    /// left out: SwiftUI's containers may be smaller than what they show (spec D-61).
    private static func clippedFrame(of view: NSView) -> NSRect {
        var frame = view.convert(view.bounds, to: nil)
        var ancestor = view.superview
        while let current = ancestor, !frame.isEmpty {
            if current is NSClipView || current is NSTextField || current.clipsToBounds || current.layer?.masksToBounds == true {
                frame = frame.intersection(current.convert(current.bounds, to: nil))
            }
            ancestor = current.superview
        }
        return frame
    }

    /// Hidden or see-through views (a page fading out, a tab kept behind) want nothing.
    static func isShown(_ view: NSView) -> Bool {
        !view.isHidden && view.alphaValue > 0.01 && (view.layer?.opacity ?? 1) > 0.01
    }

    static func isEditableText(_ view: NSView) -> Bool {
        if let field = view as? NSTextField { return field.isEditable || field.isSelectable && field.currentEditor() != nil }
        if let text = view as? NSTextView { return text.isEditable }
        // The room under a short note is the editor too, also while the note loads (spec D-59).
        if let scroll = view as? NSScrollView { return (scroll.documentView as? EditingTextView)?.isReadOnly == false }
        return false
    }
}

extension NSView {
    /// In the notch panel the cursor stays with `PanelCursor`: macOS also hands cursor updates and
    /// mouse moves straight to the views, past the panel (spec D-59).
    /// - Returns: false outside the panel, where the view sets its own cursor.
    func leavesCursorToPanel() -> Bool {
        guard let panel = window as? NotchPanel else { return false }
        PanelCursor.update(in: panel)
        return true
    }
}
