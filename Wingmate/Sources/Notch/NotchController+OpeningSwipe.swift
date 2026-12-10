import AppKit
import SwiftUI

// MARK: - The notch opens with a swipe down (spec N-35)

extension NotchController {
    /// Pointing at the closed notch only hints; a swipe down opens it. Wings keep their hover and
    /// a notification under the notch its own setting (spec DS-5).
    private var waitsForOpeningSwipe: Bool {
        (GestureSettings.shared.notchOnSwipe || model.reveal.closedBySwipe) && !settings.hoverPreview && notifications.peek == nil
    }

    private var openingSwipeZone: CGRect {
        model.isHiddenForFullScreen ? model.geometry.topEdgeZone : hoverZone
    }

    /// The pointer is on the closed notch: it opens, or grows a little and waits for the swipe.
    func openByPointing() {
        hideStrip()
        setHoveredIndicator(nil)
        setHoveredBadge(nil)
        guard waitsForOpeningSwipe else { return expand(preview: settings.hoverPreview, smart: true) }
        // The window takes the swipe; the timer notices the pointer leaving.
        panel.ignoresMouseEvents = false
        startHoverTimer()
        guard !model.reveal.hintsOpening else { return }
        prepareOpening()
        withAnimation(NotchView.quickAnimation) { model.reveal.hintsOpening = true }
    }

    /// What makes an opening slow is done while the pointer waits: the module is built unseen
    /// (NotchView), Downloads is read once so its listing is at hand (spec N-37).
    private func prepareOpening() {
        model.prepareOpening()
        guard settings.isSmartRuleOn(.download), settings.isEnabled(.tray) else { return }
        Task.detached(priority: .userInitiated) { _ = SmartOpening.recentDownload(now: Date()) }
    }

    /// The pointer left the notch, or something else took its place: back to its own size.
    func settleOpeningHint() {
        if model.reveal.closedBySwipe, !openingSwipeZone.contains(NSEvent.mouseLocation) { model.reveal.closedBySwipe = false }
        if !model.isExpanded, !openingSwipeZone.contains(NSEvent.mouseLocation) { hideDial() }
        guard model.reveal.hintsOpening else { return }
        let stays = !model.isExpanded && !callIsShown && !model.isHiddenForMissionControl && waitsForOpeningSwipe
            && openingSwipeZone.contains(NSEvent.mouseLocation)
        guard !stays else { return }
        withAnimation(NotchView.quickAnimation) { model.reveal.hintsOpening = false }
        guard !model.isExpanded, !callIsShown else { return }
        panel.ignoresMouseEvents = true
        stopHoverTimer()
    }

    /// - Returns: true when the swipe opened the notch.
    func handleOpeningSwipe(_ event: NSEvent) -> Bool {
        guard waitsForOpeningSwipe, !model.isHiddenForMissionControl, !OnboardingController.blocksNotch,
              screenshots.audioPrompt == nil, devices.current == nil,
              openingSwipeZone.contains(NSEvent.mouseLocation)
        else { return false }
        if dialSlots.contains(where: { $0 != .down }) { return handleDialSwipe(event) }
        guard revealDirection(of: event, in: \.opening) == .open else { return false }
        // A late event shows the app was held back (spec N-38).
        let lag = ProcessInfo.processInfo.systemUptime - event.timestamp
        if lag > 0.1 { DiagnosticsLog.append("notch", "swipe open event came \(Int(lag * 1000)) ms late") }
        openBySwipe(into: nil)
        return true
    }

    func openBySwipe(into feature: FeatureID?) {
        hideStrip()
        setHoveredIndicator(nil)
        setHoveredBadge(nil)
        // The rest of this swipe is no list's scrolling: a swipe up right after still closes (spec N-45).
        model.reveal.listScrolls = false
        model.reveal.mayClose = false
        expand(smart: feature == nil, into: feature)
    }
}

extension NotchView {
    /// The closed notch, a little larger while it can be swiped open (spec N-35).
    func hinted(_ size: CGSize) -> CGSize {
        model.reveal.hintsOpening ? CGSize(width: size.width + 8, height: size.height + 5) : size
    }
}

// MARK: - Opening from the notch's middle (spec N-43)

extension NotchController {
    /// The closed notch shrinks to the hardware notch, unanimated and drawn at once, so the opening
    /// spreads from its middle to both sides instead of from an off-centre row (spec N-43).
    func spreadFromNotch() {
        guard !model.isExpanded, !AppleStyle.reducesMotion else { return }
        var still = Transaction()
        still.disablesAnimations = true
        withTransaction(still) { model.reveal.opensFromNotch = true }
        panel.contentView?.layoutSubtreeIfNeeded()
        glassPanel.contentView?.layoutSubtreeIfNeeded()
    }
}
