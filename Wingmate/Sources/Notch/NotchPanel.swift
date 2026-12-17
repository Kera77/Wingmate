import AppKit
import SwiftUI

/// Borderless, non-activating panel that sits on top of the menu bar at the notch (spec N-6, N-7).
final class NotchPanel: NSPanel {
    init(contentRect: NSRect) {
        super.init(
            contentRect: contentRect,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        isFloatingPanel = true
        // In the Dev window it stands with that window, not over every app (spec U-15).
        level = AppInfo.isDevWindow ? .normal : NSWindow.Level(rawValue: NSWindow.Level.mainMenu.rawValue + 3)
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        backgroundColor = .clear
        isOpaque = false
        hasShadow = false
        isMovable = false
        hidesOnDeactivate = false
        isReleasedWhenClosed = false
        acceptsMouseMovedEvents = true
        ignoresMouseEvents = true
        // The cursor is set by `PanelCursor` alone (spec D-37).
        disableCursorRects()
    }

    /// AppKit's cursor updates are dropped, and after each mouse event the panel's own cursor is
    /// put back, so a text view or a hover cannot flick it to another look (spec D-37).
    override func sendEvent(_ event: NSEvent) {
        if event.type == .cursorUpdate {
            PanelCursor.update(in: self)
            return
        }
        super.sendEvent(event)
        switch event.type {
        case .mouseMoved, .mouseEntered, .mouseExited, .leftMouseDown, .leftMouseUp, .leftMouseDragged,
             .rightMouseDown, .rightMouseUp, .scrollWheel:
            PanelCursor.update(in: self)
        default:
            break
        }
    }

    private var hovers = LetThroughHovers()

    /// Asked by `WingmateApplication` for every hover: while the mouse goes through, they wait (spec D-77, D-78).
    func takesHover(_ event: NSEvent) -> Bool { !ignoresMouseEvents || hovers.delivers(event) }

    /// Taking the mouse again: the views the pointer already stands on hear about it now (spec D-77).
    override var ignoresMouseEvents: Bool {
        didSet {
            guard oldValue, !ignoresMouseEvents, hovers.hasMissed else { return }
            DispatchQueue.main.async { [weak self] in self?.tellMissedHovers() }
        }
    }

    private func tellMissedHovers() {
        guard !ignoresMouseEvents else { return }
        for event in hovers.takeMissed() { super.sendEvent(event) }
    }

    /// The panel only takes keyboard focus while it shows the settings, so its controls look
    /// and behave like in an active window.
    var allowsKey = false
    /// The pointer (screen point) is over the open notch, where typing must not be cut off;
    /// outside it focus may follow the mouse away (spec F-4, F-17).
    var keepsKeyboard: (CGPoint) -> Bool = { _ in true }
    /// Gives the keyboard back to the app in front for real (spec F-15c, F-17).
    var letGoOfKeyboard: () -> Void = {}

    override var canBecomeKey: Bool { allowsKey }
    override var canBecomeMain: Bool { false }

    // Allow covering the menu bar; the default implementation pushes windows below it.
    override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect {
        frameRect
    }
}

/// A window that lets the mouse through still hears of every move over it, and AppKit puts the arrow back
/// whenever the pointer crosses an invisible view's edge: over another app's text field the pointer
/// flickered. So while the mouse goes through, hovers are held back (spec D-77).
struct LetThroughHovers {
    /// Views entered meanwhile and not left yet, by tracking number.
    private var missed: [Int: NSEvent] = [:]
    var hasMissed: Bool { !missed.isEmpty }

    /// False: the window must not see this event. Leaving a view that was entered before goes through.
    mutating func delivers(_ event: NSEvent) -> Bool {
        switch event.type {
        case .mouseMoved, .cursorUpdate:
            return false
        case .mouseEntered:
            missed[event.trackingNumber] = event
            return false
        case .mouseExited:
            return missed.removeValue(forKey: event.trackingNumber) == nil
        default:
            return true
        }
    }

    mutating func takeMissed() -> [NSEvent] {
        defer { missed = [:] }
        return Array(missed.values)
    }
}

/// Lets buttons react to the first click even though the panel never becomes key.
/// Its content never slides: no "make this visible" scroll moves it, and a shift is undone and
/// logged, so the notch's top row always stays in view (spec N-26).
final class FirstMouseHostingView<Content: View>: NSHostingView<Content> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func scrollToVisible(_ rect: NSRect) -> Bool { false }

    override func cursorUpdate(with event: NSEvent) {
        if !leavesCursorToPanel() { super.cursorUpdate(with: event) }
    }

    override func setBoundsOrigin(_ newOrigin: NSPoint) {
        if newOrigin != .zero {
            DiagnosticsLog.append("notch-layout", "content shift undone: \(newOrigin)")
        }
        super.setBoundsOrigin(.zero)
    }
}
