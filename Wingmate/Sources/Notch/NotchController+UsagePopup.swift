import AppKit
import SwiftUI

extension NotchController {
    /// The usage dropped down for a new session is flicked back up (spec CS-7); nil when it is
    /// not down or the pointer is not on it.
    func handleUsagePopupScroll(_ event: NSEvent, items: [IndicatorItem], layout: IndicatorLayout) -> Bool? {
        guard notices.sessions.popupShown, notices.notice == nil,
              let index = items.firstIndex(where: { if case .sessions = $0 { true } else { false } })
        else { return nil }
        let area = layout.rect(notchRect: model.rowRect, labelHeight: items[index].labelHeight)
            .insetBy(dx: -4, dy: -NotchGeometry.topEdgeTolerance)
        guard area.contains(NSEvent.mouseLocation) else { return nil }
        if isSwipeUp(event) {
            Haptics.perform(.open, settings: settings)
            suppressIndicatorHover = true
            withAnimation(NotchView.quickAnimation) {
                notices.sessions.closePopup()
                setHoveredIndicator(nil)
            }
        }
        return true
    }
}

extension NotchController {
    /// The sessions' drop-down: a swipe up takes a session away, the row under the pointer, else
    /// the top one, however many are shown (spec CL-39, CL-44); nil when it is not down or the
    /// pointer is not on it.
    func handleSessionSwipe(_ event: NSEvent, items: [IndicatorItem], layout: IndicatorLayout) -> Bool? {
        guard let index = model.shownIndicator, items.indices.contains(index),
              case .sessions(let sessions, _, _, _, let focus) = items[index] else { return nil }
        let shown = IndicatorItem.focused(sessions, on: focus)
        guard let session = shown.first(where: { $0.id == SessionRowHover.id }) ?? shown.first else { return nil }
        let area = layout.rect(notchRect: model.rowRect, labelHeight: items[index].labelHeight)
            .insetBy(dx: -4, dy: -NotchGeometry.topEdgeTolerance)
        guard area.contains(NSEvent.mouseLocation) else { return nil }
        if isSwipeUp(event) {
            Haptics.perform(.open, settings: settings)
            // With sessions left the next one drops down without leaving the notch (spec CL-42).
            suppressIndicatorHover = false
            withAnimation(NotchView.quickAnimation) {
                notices.sessions.removeFromNotch(session)
                SessionRowHover.id = nil
                model.hoveredSessionProject = nil
                if sessions.count > 1 { setHoveredIndicator(nil) } else { dropNextDown(after: index) }
            }
        }
        return true
    }
}

extension NotchController {
    /// Each project's ring drops down its own sessions only (spec CL-37, CL-40).
    func sessionRingProject(at point: CGPoint, slot: Int, items: [IndicatorItem], layout: IndicatorLayout) -> String? {
        guard case .sessions(let sessions, _, _, _, _) = items[slot] else { return nil }
        let start = layout.center(of: slot, notchRect: model.rowRect) - layout.slotWidths[slot] * layout.scale / 2
        guard IndicatorItem.projects(sessions).count > 1 else { return nil }
        return IndicatorItem.project(
            atRingOffset: (point.x - start) / layout.scale, in: sessions, joined: IndicatorItem.sessionsJoinedToUsage(items) == slot
        )
    }

    func focusSessionRing(_ id: String?) {
        guard model.hoveredSessionProject != id else { return }
        withAnimation(NotchView.quickAnimation) { model.hoveredSessionProject = id }
    }
}
