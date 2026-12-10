import AppKit
import SwiftUI

extension NotchController {
    /// The usage dropped down for a new session is flicked back up (spec CS-7); nil when it is
    /// not down or the pointer is not on it.
    func handleUsagePopupScroll(_ event: NSEvent, items: [IndicatorItem], layout: IndicatorLayout) -> Bool? {
        guard notices.sessions.popupShown, notices.notice == nil,
              let index = items.firstIndex(where: { if case .sessions = $0 { true } else { false } })
        else { return nil }
        let area = layout.rect(notchRect: model.geometry.notchRect, labelHeight: items[index].labelHeight)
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
    /// A drop-down showing one session: a swipe up takes that session away (spec CL-39); nil
    /// when no single session is down or the pointer is not on it.
    func handleSessionSwipe(_ event: NSEvent, items: [IndicatorItem], layout: IndicatorLayout) -> Bool? {
        guard let index = model.shownIndicator, items.indices.contains(index),
              case .sessions(let sessions, _, _, _, let focus) = items[index] else { return nil }
        let shown = IndicatorItem.focused(sessions, on: focus)
        guard shown.count == 1, let session = shown.first else { return nil }
        let area = layout.rect(notchRect: model.geometry.notchRect, labelHeight: items[index].labelHeight)
            .insetBy(dx: -4, dy: -NotchGeometry.topEdgeTolerance)
        guard area.contains(NSEvent.mouseLocation) else { return nil }
        if isSwipeUp(event) {
            Haptics.perform(.open, settings: settings)
            // With sessions left the next one drops down without leaving the notch (spec CL-42).
            suppressIndicatorHover = sessions.count <= 1
            withAnimation(NotchView.quickAnimation) {
                notices.sessions.removeFromNotch(session)
                model.hoveredSessionProject = nil
                setHoveredIndicator(nil)
            }
        }
        return true
    }
}

extension NotchController {
    /// Each project's ring drops down its own sessions only (spec CL-37, CL-40).
    func focusSessionRing(at point: CGPoint, slot: Int, items: [IndicatorItem], layout: IndicatorLayout) {
        guard case .sessions(let sessions, _, _, _, _) = items[slot] else { return }
        let start = layout.center(of: slot, notchRect: model.geometry.notchRect) - layout.slotWidths[slot] / 2
        let id = IndicatorItem.projects(sessions).count > 1 ? IndicatorItem.project(atRingOffset: point.x - start, in: sessions) : nil
        guard model.hoveredSessionProject != id else { return }
        withAnimation(NotchView.quickAnimation) { model.hoveredSessionProject = id }
    }
}
