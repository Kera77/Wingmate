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
        let hasModules = pointedPillModule != nil
        guard waitsForOpeningSwipe || hasModules else { return expand(preview: settings.hoverPreview, smart: true) }
        // The window takes the swipe; the timer notices the pointer leaving.
        panel.ignoresMouseEvents = false
        startHoverTimer()
        if hasModules { pointAtPillModule(opensOnHover: !waitsForOpeningSwipe) }
        guard !model.isExpanded, !model.reveal.hintsOpening else { return }
        if !hasModules { prepareOpening() }
        withAnimation(NotchView.quickAnimation) { model.reveal.hintsOpening = true }
    }

    /// What makes an opening slow is done while the pointer waits: the module is built unseen
    /// (NotchView), the one a smart opening will bring if a rule applies (spec N-37, N-67).
    private func prepareOpening() {
        let smart = notices.notice?.opensChat != true && !OnboardingController.isRunning
        model.prepareOpening(smart ? smartOpeningFeature : nil)
    }

    /// The pointer left the notch, or something else took its place: back to its own size.
    func settleOpeningHint() {
        if model.reveal.closedBySwipe, !openingSwipeZone.contains(NSEvent.mouseLocation) { model.reveal.closedBySwipe = false }
        if !model.isExpanded, !openingSwipeZone.contains(NSEvent.mouseLocation) { hideDial() }
        guard model.reveal.hintsOpening else { return leavePillModules() }
        let stays = !model.isExpanded && !callIsShown && !model.isHiddenForMissionControl
            && (waitsForOpeningSwipe || pointedPillModule != nil) && openingSwipeZone.contains(NSEvent.mouseLocation)
        guard !stays else { return }
        leavePillModules()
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
        openDown()
        return true
    }

    /// A swipe down: the pill's module under the pointer, else the usual one (spec D-72).
    func openDown() {
        if let feature = pointedPillModule { openPillModule(feature) } else { openBySwipe(into: nil) }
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

// MARK: - Opening from the notch's middle (spec N-43), under the pointer (spec N-68)

extension NotchController {
    /// The closed notch shrinks to the hardware notch, unanimated and drawn at once, so the opening
    /// spreads from its middle to both sides instead of from an off-centre row (spec N-43).
    func spreadFromNotch() {
        guard !model.isExpanded, !AppleStyle.reducesMotion else { return }
        var still = Transaction()
        still.disablesAnimations = true
        // The pill's modules fly out of its middle (spec D-73).
        let start = !model.pillModules.isEmpty ? 0
            : Self.openingStart(pointer: NSEvent.mouseLocation, notch: model.geometry.notchRect, openWidth: model.openSize.width)
        withTransaction(still) {
            model.reveal.opensAt = start
            model.reveal.opensFromNotch = true
        }
        panel.contentView?.layoutSubtreeIfNeeded()
        glassPanel.contentView?.layoutSubtreeIfNeeded()
    }

    /// The opening starts under the pointer on the closed notch's row, as far as the open panel
    /// reaches; a pointer elsewhere (a shortcut) starts it in the middle (spec N-68).
    nonisolated static func openingStart(pointer: CGPoint, notch: CGRect, openWidth: CGFloat) -> CGFloat {
        let offset = pointer.x - notch.midX
        guard pointer.y >= notch.minY - 8, abs(offset) <= openWidth / 2 else { return 0 }
        let reach = max(0, (openWidth - notch.width) / 2)
        return min(max(offset, -reach), reach).rounded()
    }
}
