import AppKit

// MARK: - A swipe up closes the notch (spec N-36, TE-11)

extension NotchController {
    /// After a list scrolled, a swipe up closes only once it has rested this long.
    private static let restAfterScroll: TimeInterval = 0.7

    /// A swipe up over the module closes the notch; a list with more below scrolls instead.
    /// - Returns: true when the swipe closed it.
    func closesBySwipe(_ event: NSEvent) -> Bool {
        // A pinned panel closes too (spec N-46), and the settings (spec N-70).
        guard !model.isShowingToggles, !model.isShowingOverlayPage, !model.isArrangingHome
        else { return false }
        if event.phase.contains(.began) {
            let free = isFreeForClosingSwipe
            model.reveal.mayClose = event.timestamp - model.reveal.lastScrolled > Self.restAfterScroll && free
            model.reveal.listScrolls = !free
        }
        // Only a list's own scrolling counts: the rest of the swipe that opened the notch does not (spec N-45).
        if model.reveal.listScrolls { model.reveal.lastScrolled = event.timestamp }
        guard !event.phase.isEmpty, revealDirection(of: event) == .close, model.reveal.mayClose else { return false }
        collapse()
        // The pointer may still be on the notch: it stays closed until the pointer leaves.
        model.reveal.closedBySwipe = true
        return true
    }

    /// Nothing under the pointer takes the scrolling. In Wings mode the top row folds back (spec PV-12).
    private var isFreeForClosingSwipe: Bool {
        if wingsTopRow.contains(NSEvent.mouseLocation) { return !settings.hoverPreview }
        if model.currentFeature == .terminal, !model.isShowingSettings { return TerminalStore.shared.selected?.view.isAtEnd != false }
        guard let content = panel.contentView else { return true }
        return !Self.scrollsDown(in: content, at: panel.convertPoint(fromScreen: NSEvent.mouseLocation))
    }

    private static func scrollsDown(in view: NSView, at point: NSPoint) -> Bool {
        // Not the switcher kept ready unseen (spec AS-30).
        guard PanelCursor.isShown(view) else { return false }
        if let scroll = view as? NSScrollView, !scroll.isHiddenOrHasHiddenAncestor, !scroll.isAtEnd,
           scroll.convert(scroll.bounds, to: nil).contains(point) { return true }
        return view.subviews.contains { scrollsDown(in: $0, at: point) }
    }
}
