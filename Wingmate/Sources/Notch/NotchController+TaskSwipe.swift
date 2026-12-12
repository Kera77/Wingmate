import AppKit
import SwiftUI

extension NotchController {
    /// A swipe up on the overdue row under the notch (or on the counter while it shows one) hides
    /// it for 30 minutes (spec R-29); nil when the pointer is not there. The list below scrolls.
    func handleOverdueScroll(_ event: NSEvent, items: [IndicatorItem], layout: IndicatorLayout) -> Bool? {
        guard notices.notice == nil, !settings.noticesBeside,
              let index = items.firstIndex(where: { if case .tasks(let count) = $0 { !count.overdue.isEmpty } else { false } })
        else { return nil }
        let area = layout.rect(notchRect: model.geometry.notchRect, labelHeight: items[index].restingLabelHeight)
            .insetBy(dx: -4, dy: -NotchGeometry.topEdgeTolerance)
        guard area.contains(NSEvent.mouseLocation), abs(event.scrollingDeltaY) >= abs(event.scrollingDeltaX) else { return nil }
        if isSwipeUp(event) {
            Haptics.perform(.open, settings: settings)
            suppressIndicatorHover = true
            withAnimation(NotchView.quickAnimation) {
                tasks.snoozeOverdue()
                setHoveredIndicator(nil)
            }
        }
        return true
    }

    /// A swipe up on a hovered meeting countdown hides it, as its X does (spec K-40); the
    /// announced meeting keeps its own swipe (its row folds away, the countdown stays).
    func handleMeetingCountdownScroll(_ event: NSEvent, items: [IndicatorItem], layout: IndicatorLayout) -> Bool? {
        guard let index = model.hoveredIndicator, items.indices.contains(index),
              case .meeting(let meeting, _) = items[index], meeting.id != calendar.announcement?.id else { return nil }
        let area = layout.rect(notchRect: model.geometry.notchRect, labelHeight: items[index].labelHeight)
            .insetBy(dx: -4, dy: -NotchGeometry.topEdgeTolerance)
        guard area.contains(NSEvent.mouseLocation), abs(event.scrollingDeltaY) >= abs(event.scrollingDeltaX) else { return nil }
        if isSwipeUp(event) {
            Haptics.perform(.open, settings: settings)
            suppressIndicatorHover = true
            withAnimation(NotchView.quickAnimation) {
                calendar.dismissIndicator(meeting)
                setHoveredIndicator(nil)
            }
        }
        return true
    }

    /// Over the tasks drop-down with its list picker a sideways swipe changes the list (spec R-19);
    /// nil when the pointer is not on it.
    func handleTaskListScroll(_ event: NSEvent, items: [IndicatorItem], layout: IndicatorLayout) -> Bool? {
        guard let index = model.hoveredIndicator, items.indices.contains(index),
              case .tasks(let count) = items[index], count.isSplit else { return nil }
        let area = layout.rect(notchRect: model.geometry.notchRect, labelHeight: items[index].labelHeight)
            .insetBy(dx: 0, dy: -NotchGeometry.topEdgeTolerance)
        guard area.contains(NSEvent.mouseLocation) else { return nil }
        // Vertical scrolling stays with the list of tasks.
        return handleSidewaysSwipe(event) { direction in
            withAnimation(Self.animation) { _ = tasks.stepList(by: direction == .next ? 1 : -1) }
        }
    }

    /// Over the player dropped down from the cover a sideways swipe changes the track: fingers left
    /// the next, right the previous (spec MU-20); nil when the pointer is not on it.
    func handleMusicSwipe(_ event: NSEvent, items: [IndicatorItem], layout: IndicatorLayout) -> Bool? {
        guard let index = model.hoveredIndicator, items.indices.contains(index), case .music = items[index] else { return nil }
        let area = layout.rect(notchRect: model.geometry.notchRect, labelHeight: items[index].labelHeight)
            .insetBy(dx: 0, dy: -NotchGeometry.topEdgeTolerance)
        guard area.contains(NSEvent.mouseLocation) else { return nil }
        return handleSidewaysSwipe(event) { direction in
            Haptics.perform(.featureSwitch, settings: settings)
            if direction == .next { music.next() } else { music.previous() }
        }
    }

    /// One step per sideways swipe over a drop-down. Returns: whether the event belongs to such a swipe.
    private func handleSidewaysSwipe(_ event: NSEvent, step: (NavigationDirection) -> Void) -> Bool {
        let fingerDeltaX = event.isDirectionInvertedFromDevice ? event.scrollingDeltaX : -event.scrollingDeltaX
        let phase = Self.phase(of: event)
        if let direction = taskListSwipe.handle(
            phase: phase, isMomentum: !event.momentumPhase.isEmpty, fingerDeltaX: fingerDeltaX, deltaY: event.scrollingDeltaY
        ) {
            step(direction)
        }
        return taskListSwipe.isHorizontalGesture && (phase != .none || !event.momentumPhase.isEmpty)
    }
}

extension NotchController {
    /// The last task was checked off in the counter's list (only the tasks list holds its height,
    /// spec R-30): the list folds away smoothly, and the icon that moves into the counter's place
    /// does not drop its details down (spec R-33).
    func tasksChanged() {
        guard model.heldLabelHeight != nil, tasks.shown == nil else { return }
        suppressIndicatorHover = true
        setHoveredIndicator(nil)
    }
}
