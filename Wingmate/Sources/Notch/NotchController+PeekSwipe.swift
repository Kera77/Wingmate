import AppKit
import SwiftUI

// MARK: - Notifications under the notch open with a swipe down (spec DS-4)

extension NotchController {
    /// With swipe drop-downs on, the small notifications under the closed notch (a new
    /// notification, a Beeper message, a screenshot just made) wait for a swipe instead of hover.
    var peeksWaitForSwipe: Bool {
        GestureSettings.shared.dropdownsOnSwipe && !settings.noticesBeside
    }

    /// The pointer is on the screenshot or recording just made (its pop-up under the notch).
    var isOverScreenshotPeek: Bool {
        guard screenshots.peek != nil else { return false }
        return model.geometry.keepOpenZone(for: model.geometry.screenshotPeekSize).contains(NSEvent.mouseLocation)
    }

    /// The pointer is on the notification under the notch (or the notch above it), both rows of
    /// two: the same zone as where it is drawn, widened and moved with the row beside the notch
    /// (spec E-24b, E-37). The centred peek's own size missed the lower row's sides.
    var isOverNotificationPeek: Bool {
        guard notifications.peek != nil else { return false }
        let zone = model.geometry.keepOpenZone(for: notifications.peekSize(in: model.geometry))
        return zone.contains(NSEvent.mouseLocation) || hoverZone.contains(NSEvent.mouseLocation)
    }

    /// A swipe down over the notification opens its card (when it waits for a swipe, spec DS-4),
    /// over the screenshot always the editor (spec SH-26); a swipe up puts the small pop-up away
    /// (spec DS-6), the screenshot's in Wings mode too.
    /// - Returns: true when the event was used.
    func handlePeekSwipe(_ event: NSEvent) -> Bool {
        guard !model.isExpanded, !callIsShown else { return false }
        let overShot = isOverScreenshotPeek
        guard overShot || (!settings.noticesBeside && isOverNotificationPeek) else { return false }
        guard let direction = revealDirection(of: event) else { return overShot || peeksWaitForSwipe }
        switch direction {
        case .close:
            foldPeekAway {
                if overShot { screenshots.clearPeek() } else { notifications.clearPeek() }
            }
        case .open:
            guard overShot || peeksWaitForSwipe else { return false }
            Haptics.perform(.open, settings: settings)
            if overShot {
                if let shot = screenshots.peek, !shot.isVideo { openScreenshotEditor(shot.url, fromPeek: true) }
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
    func revealDirection(
        of event: NSEvent, in gathered: ReferenceWritableKeyPath<DropdownReveal, RevealSwipe> = \.swipe
    ) -> RevealSwipe.Direction? {
        let began: Bool? = event.phase.isEmpty && event.momentumPhase.isEmpty ? nil : event.phase.contains(.began)
        // Positive = fingers moved down, regardless of "natural scrolling".
        let fingerDown = event.isDirectionInvertedFromDevice ? event.scrollingDeltaY : -event.scrollingDeltaY
        return model.reveal[keyPath: gathered].handle(
            fingerDown: fingerDown, across: event.scrollingDeltaX, began: began,
            isMomentum: !event.momentumPhase.isEmpty, time: event.timestamp
        )
    }

    /// The notice is what is written under the notch: a swipe up puts it away (spec CN-1).
    func handleNoticeScroll(_ event: NSEvent, layout: IndicatorLayout) -> Bool {
        guard let notice = notices.notice, noticeArea(for: layout).contains(NSEvent.mouseLocation) else { return false }
        // "Claude / ChatGPT finished" opens downwards to tell its task, also in Wings mode (spec CN-10, CN-11, CN-13).
        if notice.isAIFinished { return handleNoticeTaskSwipe(event, hasTask: notice.hasDetails) }
        if isSwipeUp(event), notice.whatsNew == nil { // What's new stays (spec WN-7).
            foldPeekAway { notices.dismiss() }
        }
        return true
    }

    /// Over "Claude finished": a swipe down shows its task, a swipe up puts the notice away,
    /// also while its task shows (spec CN-10, CN-16).
    func handleNoticeTaskSwipe(_ event: NSEvent, hasTask: Bool) -> Bool {
        guard let direction = revealDirection(of: event) else { return true }
        switch direction {
        case .open where !hasTask:
            nudgeNoticeTask()
        case .open:
            guard !notices.revealsTask else { return true }
            Haptics.perform(.open, settings: settings)
            withAnimation(Self.animation) { notices.revealsTask = true }
        case .close:
            // Opened or not, one swipe up puts the whole notice away (spec CN-16).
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
