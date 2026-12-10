import AppKit
import SwiftUI

// MARK: - Incoming call (spec P-1…P-3)

extension NotchController {
    /// The call card takes the place of everything else at the notch while the phone rings.
    func callChanged() {
        let isRinging = calls.call != nil
        if isRinging, !callIsShown {
            if model.isExpanded { collapse() }
            setHoveredIndicator(nil)
            setHoveredBadge(nil)
            callIsShown = true
            DiagnosticsLog.append("calls", "call card shown; under it: peek=\(notifications.peek != nil) "
                + "meeting=\(calendar.announcement != nil)")
            // The card takes the mouse, which hides mouse-moved events: poll the pointer.
            startHoverTimer()
        } else if !isRinging, callIsShown {
            callIsShown = false
            DiagnosticsLog.append("calls", "call card gone; under it: peek=\(notifications.peek != nil) "
                + "meeting=\(calendar.announcement != nil) expanded=\(model.isExpanded)")
            if panel.allowsKey {
                panel.allowsKey = false
                panel.resignKey()
            }
            // What came during the call (a notification, the announced meeting) takes the pointer back (spec P-9).
            if model.isExpanded {
                startHoverTimer()
            } else {
                stopHoverTimer()
                panel.ignoresMouseEvents = true
                settleCollapsedMouse(at: NSEvent.mouseLocation)
            }
            return
        }
        if callIsShown { updateCallInteraction() }
    }

    /// The card's buttons take clicks; the message field takes the keyboard.
    func updateCallInteraction() {
        let geometry = model.geometry
        let area = geometry.keepOpenZone(for: geometry.callSize(composing: calls.isComposing))
        panel.ignoresMouseEvents = !area.contains(NSEvent.mouseLocation)
        let wantsKeyboard = calls.isComposing
        guard panel.allowsKey != wantsKeyboard else { return }
        panel.allowsKey = wantsKeyboard
        if wantsKeyboard {
            panel.makeKey()
        } else {
            panel.resignKey()
        }
    }
}

// MARK: - Keyboard while typing a new task

extension NotchController {
    /// Focus following the mouse leaves the keys here while the pointer is on the open panel, and
    /// while the drop-down's New task is being typed (spec F-17, R-43).
    func keepsKeyboard(at point: CGPoint) -> Bool {
        keepOpenZone.contains(point) || model.isExpanded && reminders.newTaskOnTop
    }
}
