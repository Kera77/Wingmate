import AppKit

/// Wingmate's windows that let the mouse through never touch the pointer's look (spec D-78). AppKit still
/// hears of the mouse over them, and hands its cursor updates and enter/leave events straight to the views,
/// past the window's own `sendEvent`: each one put the arrow back over another app's text, and the pointer
/// stuttered. Here they stop before any window or view sees them.
final class WingmateApplication: NSApplication {
    override func sendEvent(_ event: NSEvent) {
        switch event.type {
        case .mouseMoved, .mouseEntered, .mouseExited, .cursorUpdate:
            if !takesHover(event) { return }
        default:
            break
        }
        super.sendEvent(event)
    }

    private func takesHover(_ event: NSEvent) -> Bool {
        if let panel = event.window as? NotchPanel { return panel.takesHover(event) }
        if let window = event.window { return !window.ignoresMouseEvents }
        // No window named: only over one of Wingmate's own that takes the mouse.
        let point = NSEvent.mouseLocation
        return windows.contains { $0.isVisible && !$0.ignoresMouseEvents && $0.frame.contains(point) }
    }
}
