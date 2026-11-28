import AppKit
import SwiftUI

// MARK: - Notifications under the notch open with a swipe down (spec DS-4)

extension NotchController {
    /// With swipe drop-downs on, the small notifications under the closed notch (a new
    /// notification, a Beeper message, a screenshot just made) wait for a swipe instead of hover.
    var peeksWaitForSwipe: Bool {
        GestureSettings.shared.dropdownsOnSwipe && !settings.noticesBeside
    }

    /// The pointer is on the screenshot just made (its pop-up under the notch).
    var isOverScreenshotPeek: Bool {
        guard let shot = screenshots.peek, !shot.isVideo else { return false }
        return model.geometry.keepOpenZone(for: model.geometry.peekSize).contains(NSEvent.mouseLocation)
    }

    /// The pointer is on the notification under the notch (or the notch above it).
    var isOverNotificationPeek: Bool {
        guard notifications.peek != nil else { return false }
        let zone = model.geometry.keepOpenZone(for: notifications.peekSize(in: model.geometry))
        return zone.contains(NSEvent.mouseLocation)
    }

    /// A swipe down over the notification opens its card, over the screenshot the editor (when
    /// they wait for a swipe, spec DS-4); a swipe up puts the small pop-up away (spec DS-6).
    /// - Returns: true when the event was used.
    func handlePeekSwipe(_ event: NSEvent) -> Bool {
        guard !settings.noticesBeside, !model.isExpanded, !callIsShown else { return false }
        let overShot = isOverScreenshotPeek
        guard overShot || isOverNotificationPeek else { return false }
        guard let direction = revealDirection(of: event) else { return peeksWaitForSwipe }
        switch direction {
        case .close:
            foldPeekAway {
                if overShot { screenshots.clearPeek() } else { notifications.clearPeek() }
            }
        case .open:
            guard peeksWaitForSwipe else { return false }
            Haptics.perform(.open, settings: settings)
            if overShot, let shot = screenshots.peek {
                openScreenshotEditor(shot.url, fromPeek: true)
            } else {
                hideStrip()
                setHoveredIndicator(nil)
                setHoveredBadge(nil)
                expand()
            }
        }
        return true
    }
}

extension NotchController {
    /// Feeds the scroll event to the swipe being gathered; a direction once a swipe completes.
    func revealDirection(of event: NSEvent) -> RevealSwipe.Direction? {
        let began: Bool? = event.phase.isEmpty && event.momentumPhase.isEmpty ? nil : event.phase.contains(.began)
        // Positive = fingers moved down, regardless of "natural scrolling".
        let fingerDown = event.isDirectionInvertedFromDevice ? event.scrollingDeltaY : -event.scrollingDeltaY
        return model.reveal.swipe.handle(
            fingerDown: fingerDown, across: event.scrollingDeltaX, began: began,
            isMomentum: !event.momentumPhase.isEmpty, time: event.timestamp
        )
    }

    /// The notice is what is written under the notch: a swipe up puts it away (spec CN-1).
    func handleNoticeScroll(_ event: NSEvent, layout: IndicatorLayout) -> Bool {
        guard let notice = notices.notice, noticeArea(for: layout).contains(NSEvent.mouseLocation) else { return false }
        // "Claude / ChatGPT finished" opens downwards to tell its task, also in Wings mode (spec CN-10, CN-11, CN-13).
        if notice.isAIFinished { return handleNoticeTaskSwipe(event, hasTask: notice.task != nil) }
        if isSwipeUp(event), notice.whatsNew == nil { // What's new stays (spec WN-7).
            foldPeekAway { notices.dismiss() }
        }
        return true
    }

    /// Over "Claude finished": a swipe down shows its task, a swipe up folds it first, then
    /// puts the notice away (spec CN-10, CN-1).
    func handleNoticeTaskSwipe(_ event: NSEvent, hasTask: Bool) -> Bool {
        guard let direction = revealDirection(of: event) else { return true }
        switch direction {
        case .open where !hasTask:
            nudgeNoticeTask()
        case .open:
            guard !notices.revealsTask else { return true }
            Haptics.perform(.open, settings: settings)
            withAnimation(Self.animation) { notices.revealsTask = true }
        case .close where notices.revealsTask:
            withAnimation(Self.animation) { notices.revealsTask = false }
        case .close:
            foldPeekAway { notices.dismiss() }
        }
        return true
    }

    /// Nothing to tell: the notice gives a little and springs back (spec CN-14).
    private func nudgeNoticeTask() {
        guard !notices.nudgesTask else { return }
        withAnimation(.easeOut(duration: 0.12)) { notices.nudgesTask = true }
        Task { @MainActor [notices] in
            try? await Task.sleep(for: .milliseconds(140))
            withAnimation(.spring(response: 0.3, dampingFraction: 0.45)) { notices.nudgesTask = false }
        }
    }
}
