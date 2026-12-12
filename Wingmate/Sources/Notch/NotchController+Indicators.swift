import AppKit
import SwiftUI

// MARK: - Countdown hover (spec K-8d, K-8e)

extension NotchController {
    /// Which countdown beside the closed notch is under the pointer (spec K-8d). The panel
    /// ignores the mouse while closed, so this is computed from the pointer position.
    /// The closed notch's row as it is laid out now: indicators and the badges that fit.
    struct CollapsedRow {
        let layout: IndicatorLayout
        let fit: BadgeFit
        let items: [IndicatorItem]
    }

    /// The music player has dropped down under the closed notch (spec MU-10).
    var showsMusicDropdown: Bool {
        guard let index = model.hoveredIndicator, !model.isExpanded else { return false }
        let items = collapsedRow().items
        guard items.indices.contains(index), case .music = items[index] else { return false }
        return true
    }

    func collapsedRow() -> CollapsedRow {
        let found = IndicatorItem.items(
            meetings: calendar.indicatorEvents, usage: claudeUsage.notchLimits(sessionsPopup: notices.sessions.popupShown),
            sessions: notices.sessions.notchSessions(), codexDeploy: notices.sessions.ringDeploy(for: .chatgpt),
            working: chat.isWorking,
            lowBatteries: battery.warnings, tasks: tasks.shown, music: music.indicator.glance, stats: stats.indicator.slotValues,
            recording: screenshots.recording, tools: ToolsService.shared.glance, teams: TeamsService.shared.indicator,
            cleaner: CleanerService.shared.notchGlance, focus: FocusModeService.shared.active,
            watch: ScreenWatchService.shared.glance
        )
        let unfolded = IndicatorItem.unfoldingUsage(
            found, hovered: model.shownIndicator, wings: settings.noticesBeside, toolsBeside: settings.toolsControlsBeside,
            sessionFocus: model.hoveredSessionProject
        )
        let items = IndicatorItem.fittingSessions(
            IndicatorItem.focusingPopup(unfolded, on: notices.sessions.popupShown ? notices.sessions.popupProject : nil),
            room: model.rightUnfolded ? nil : model.rightRoom
        )
        let fit = BadgeFit.make(badges: badges.visible, items: items, room: model.badgeRoom, unfolded: model.badgesUnfolded)
        return CollapsedRow(layout: model.foldedLayout(items: items, fit: fit), fit: fit, items: items)
    }

    func updateHoveredIndicator() {
        // A menu opened from a drop-down keeps it (spec N-22).
        // Brought back by a pinch, a drop-down stays until the pointer moves (spec N-29).
        guard !OpenMenus.isOpen, !holdsRestoredHover() else { return }
        let row = collapsedRow()
        let (layout, fit, items) = (row.layout, row.fit, row.items)
        let shownBadges = fit.shown
        let point = NSEvent.mouseLocation
        if notifications.peek == nil, opensWhatsNew(at: point, layout: layout) || opensTrayForDownload(at: point, layout: layout)
            || opensAnswer(at: point, layout: layout) || bringsAskerForward(at: point, layout: layout) {
            return
        }
        let besideMeeting = settings.noticesBeside && calendar.announcement != nil || isTrackBeside
        setOverNotice((notices.notice != nil || besideMeeting) && notifications.peek == nil && model.hoveredIndicator == nil
            && noticeArea(for: layout).contains(point))
        if besideMeeting || settings.noticesBeside && (notifications.peek != nil || notices.notice != nil) {
            // The notice beside the notch covers the row (spec PV-13, PV-37).
            setHoveredIndicator(nil)
            setHoveredBadge(nil)
            return
        }
        // Just after a notice was flicked away the icons under it wait (spec PV-59).
        guard !isIndicatorHoverPaused, !layout.isEmpty else {
            setHoveredIndicator(nil)
            setHoveredBadge(nil)
            return
        }
        let geometry = model.geometry
        if notifications.peek != nil {
            // Over a notification the row stays clickable, but no details drop down (spec E-24).
            setHoveredIndicator(nil)
            setHoveredBadge(layout.badge(at: point, notchRect: geometry.notchRect).map { shownBadges[$0].id })
            return
        }
        if unfoldBadgesIfNeeded(at: point, layout: layout, hidden: fit.hidden) { return }
        // A badge being clicked or dragged stays the hovered one.
        if model.hoveredBadge != nil, NSEvent.pressedMouseButtons != 0 { return }
        let badge = layout.badge(at: point, notchRect: geometry.notchRect).map { shownBadges[$0].id }
        if badge == nil, isOnBadgeList(at: point, layout: layout, shown: shownBadges) {
            setHoveredIndicator(nil)
            return
        }
        if let badge, !settlesOn("b" + badge) { return }
        setHoveredBadge(badge)
        guard badge == nil, !items.isEmpty else {
            setHoveredIndicator(nil)
            return
        }
        hoverIndicator(at: point, items: items, layout: layout)
    }

    /// A notice beside the notch was put away less than two seconds ago (spec PV-59).
    private var isIndicatorHoverPaused: Bool {
        guard let until = indicatorHoverPausedUntil else { return false }
        if Date() < until { return true }
        indicatorHoverPausedUntil = nil
        return false
    }

    /// The indicator under the pointer, or the details it has moved down onto.
    private func hoverIndicator(at point: CGPoint, items: [IndicatorItem], layout: IndicatorLayout) {
        let geometry = model.geometry
        if suppressIndicatorHover {
            let area = layout.rect(notchRect: geometry.notchRect, labelHeight: IndicatorLayout.labelHeight)
                .insetBy(dx: -4, dy: -NotchGeometry.topEdgeTolerance)
            if area.contains(point) {
                setHoveredIndicator(nil)
                return
            }
            suppressIndicatorHover = false
        }
        if let slot = layout.slot(at: point, notchRect: geometry.notchRect) {
            guard settlesOn("i\(slot)") else { return }
            if case .cleaner = items[slot] { return openCleanerFromIndicator() }
            // The cover and the stats open their module (spec MU-2, SY-7).
            // With a warning the stats drop it down with an X instead (spec SY-10).
            if let feature = items[slot].opensModule, feature != .stats || stats.indicator.warnings.isEmpty {
                openFromIndicator(feature)
                return
            }
            // The ring's project goes in with the hover, so the other project's sessions never flash in (spec CL-50).
            let project = sessionRingProject(at: point, slot: slot, items: items, layout: layout)
            setHoveredIndicator(slot, sessionProject: project)
            focusSessionRing(project)
        } else {
            setHoveredIndicator(labelIndex(at: point, items: items, layout: layout))
        }
        // The tasks list keeps its height while hovered: checking off the last row does not
        // shrink it away from under the pointer (spec R-30).
        if let index = model.hoveredIndicator, items.indices.contains(index), case .tasks = items[index] {
            model.holdLabel(height: items[index].labelHeight)
        }
        // Hovering the sessions keeps their pop-up (spec CS-7).
        if let index = model.hoveredIndicator, items.indices.contains(index), case .sessions = items[index] {
            notices.sessions.touchPopup()
        }
    }

    /// While one icon's details are down, passing over another icon on the way does not swap
    /// them: it takes over only once the pointer rests on it (spec N-23).
    private func settlesOn(_ target: String) -> Bool {
        let current = model.hoveredIndicator.map { "i\($0)" } ?? model.hoveredBadge.map { "b" + $0 }
        guard let current, current != target else {
            pendingHover = nil
            return true
        }
        let now = Date()
        if pendingHover?.target != target { pendingHover = (target, now) }
        guard let since = pendingHover?.since, now.timeIntervalSince(since) >= 0.3 else { return false }
        pendingHover = nil
        return true
    }

    func openFromIndicator(_ feature: FeatureID) {
        guard settings.isEnabled(feature) else { return }
        noteEdgeOrigin()
        setHoveredIndicator(nil, opening: true)
        setHoveredBadge(nil)
        // Opens on the module itself: nothing of the previous one under it (spec N-34).
        expand(fromEdge: true, into: feature)
        withAnimation(Self.animation) { model.select(feature, remember: false, exact: true) }
    }

    /// Moving down onto the hovered badge's list keeps it open (spec B-10).
    private func isOnBadgeList(at point: CGPoint, layout: IndicatorLayout, shown: [BadgeItem]) -> Bool {
        guard let current = shown.first(where: { $0.id == model.shownBadge }) else { return false }
        let height = IndicatorLayout.badgeDropdownHeight(rows: notifications.badgeListRows(for: current, beeper: beeper))
        let area = layout.rect(notchRect: model.geometry.notchRect, labelHeight: height)
            .insetBy(dx: 0, dy: -NotchGeometry.topEdgeTolerance)
        return area.contains(point)
    }

    /// The item whose details under the notch are under the pointer: the hovered one (moving down
    /// onto its details keeps them), or the announced meeting, which shows without hover (spec
    /// K-8f). The panel then takes the mouse, so a click on its X or Join never reaches the app
    /// behind the notch (spec K-8i).
    private func labelIndex(at point: CGPoint, items: [IndicatorItem], layout: IndicatorLayout) -> Int? {
        // Beside the notch the announced meeting has no row under it (spec PV-67).
        let announced = settings.noticesBeside ? nil : calendar.announcement.flatMap { announcement in
            items.firstIndex { if case .meeting(let item, _) = $0 { item.id == announcement.id } else { false } }
        }
        // The usage dropped down for a new session is under the pointer like a hovered one (spec CS-7).
        let popup = notices.sessions.popupShown && notices.notice == nil
            ? items.firstIndex { if case .sessions = $0 { true } else { false } } : nil
        // Overdue tasks' thin rows: moving onto them drops the tasks' list down (spec R-26).
        let overdue = notices.notice == nil && !settings.noticesBeside
            ? items.firstIndex { if case .tasks(let count) = $0 { !count.overdue.isEmpty } else { false } } : nil
        let hovered = model.hoveredIndicator.flatMap { items.indices.contains($0) ? $0 : nil }
        guard let index = hovered ?? announced ?? popup ?? overdue else { return nil }
        let height = hovered == nil || model.shownIndicator == nil
            ? items[index].restingLabelHeight : max(items[index].labelHeight, model.heldLabelHeight ?? 0)
        let area = layout.rect(notchRect: model.geometry.notchRect, labelHeight: height)
            .insetBy(dx: 0, dy: -NotchGeometry.topEdgeTolerance)
        return area.contains(point) ? index : nil
    }

    /// While a countdown is hovered the closed panel takes the mouse (for the X button) and the
    /// pointer is polled, since the panel then hides the mouse-moved events from the monitor.
    /// opening: the panel opens next, so the module built unseen stays through it (spec N-41).
    func setHoveredIndicator(_ index: Int?, opening: Bool = false, sessionProject: String? = nil) {
        guard model.hoveredIndicator != index else { return }
        // As quick as a badge's list, so the drop-down keeps up with its shadow (spec B-17).
        withAnimation(NotchView.quickAnimation) {
            model.setHovered(indicator: index)
            model.hoveredSessionProject = sessionProject
        }
        if !opening { prebuildModule(of: index) }
        updateCollapsedInteraction()
    }

    private func setOverNotice(_ over: Bool) {
        guard isOverNotice != over else { return }
        isOverNotice = over
        updateCollapsedInteraction()
    }

    /// The app badge under the pointer can be clicked and dragged (spec B-6, B-7).
    func setHoveredBadge(_ id: String?) {
        guard model.hoveredBadge != id else { return }
        withAnimation(NotchView.quickAnimation) { model.setHovered(badge: id) }
        if let id { badges.acknowledge(id) }
        updateCollapsedInteraction()
    }

    /// The "+" unfolds the hidden badges while the pointer is on it; they fold back when the
    /// pointer leaves the row left of the notch (spec B-8).
    /// - Returns: true if the badges just unfolded (the layout changes with it).
    func unfoldBadgesIfNeeded(at point: CGPoint, layout: IndicatorLayout, hidden: Int) -> Bool {
        let notch = model.geometry.notchRect
        let inRow = point.y >= notch.minY && point.y <= notch.maxY + NotchGeometry.topEdgeTolerance
        if unfoldSideIfNeeded(at: point, layout: layout, inRow: inRow) { return true }
        if hidden > 0, inRow, let chip = layout.overflowRange(notchRect: notch), chip.contains(point.x) {
            withAnimation(Self.animation) { model.setBadgesUnfolded(true) }
            updateCollapsedInteraction()
            return true
        }
        if model.badgesUnfolded {
            let onBadges = inRow && (layout.leftRange(notchRect: notch).map { ($0.lowerBound - 6)...$0.upperBound } ?? 0...0)
                .contains(point.x)
            // An open drop-down keeps the side open until the pointer leaves it too (spec B-18).
            let isBusy = model.hoveredBadge != nil || model.hoveredIndicator != nil
            if !onBadges, !isBusy, NSEvent.pressedMouseButtons == 0 {
                withAnimation(Self.animation) { model.setBadgesUnfolded(false) }
                updateCollapsedInteraction()
            }
        }
        if model.rightUnfolded {
            let onRight = inRow && ((notch.maxX - 6)...(notch.maxX + layout.rightWidth + 6)).contains(point.x)
            if !onRight, model.hoveredIndicator == nil, NSEvent.pressedMouseButtons == 0 {
                withAnimation(Self.animation) { model.setRightUnfolded(false) }
                updateCollapsedInteraction()
            }
        }
        return false
    }

    func updateCollapsedInteraction() {
        guard !model.isExpanded else { return }
        let isActive = model.hoveredIndicator != nil || model.hoveredBadge != nil || model.badgesUnfolded
            || model.rightUnfolded || isOverNotice
        panel.ignoresMouseEvents = !isActive
        if isActive {
            startHoverTimer()
        } else {
            stopHoverTimer()
        }
    }
}

// MARK: - Meeting announcement (spec K-8f)

extension NotchController {
    /// A two-finger swipe up over the announced meeting's name, or over a sticky notice, closes
    /// it (spec K-8f, CN-1).
    func handleCollapsedScroll(_ event: NSEvent) -> Bool {
        if handleWingsPeekScroll(event) || handlePeekSwipe(event) { return true }
        guard notifications.peek == nil, !callIsShown, !model.isExpanded else { return false }
        if handleOpeningSwipe(event) { return true }
        if let handled = handleBadgeChatSwipe(event) ?? (isFarFromBareRow(NSEvent.mouseLocation) ? false : nil) { return handled }
        // The same row as the hover's, so the places match (spec CS-29).
        let row = collapsedRow()
        let (items, layout) = (row.items, row.layout)
        if let handled = handleDevicePeekScroll(event) ?? handleTrackAnnouncementScroll(event, items: items, layout: layout)
            ?? handleOverdueScroll(event, items: items, layout: layout)
            ?? handleTaskListScroll(event, items: items, layout: layout) ?? handleMusicSwipe(event, items: items, layout: layout)
            ?? handleMeetingCountdownScroll(event, items: items, layout: layout) {
            return handled
        }
        if let handled = handleBesideMeetingScroll(event) ?? handleUsagePopupScroll(event, items: items, layout: layout)
            ?? handleSessionSwipe(event, items: items, layout: layout) {
            return handled
        }
        let announced = calendar.announcement.flatMap { announcement in
            items.firstIndex { if case .meeting(let item, _) = $0 { item.id == announcement.id } else { false } }
        }
        guard let announced else {
            // No announcement: the notice is what is written under the notch.
            return handleNoticeScroll(event, layout: layout)
        }
        let area = layout.rect(notchRect: model.geometry.notchRect, labelHeight: items[announced].labelHeight)
            .insetBy(dx: -4, dy: -NotchGeometry.topEdgeTolerance)
        guard area.contains(NSEvent.mouseLocation) else { return false }
        if isSwipeUp(event) {
            Haptics.perform(.open, settings: settings)
            suppressIndicatorHover = true
            withAnimation(NotchView.quickAnimation) {
                calendar.dismissAnnouncement()
                setHoveredIndicator(nil)
            }
        }
        return true
    }
}

extension NotchController {
    /// A device notice is flicked away upwards (spec DV-14); nil when the pointer is not on one.
    private func handleDevicePeekScroll(_ event: NSEvent) -> Bool? {
        guard devices.current != nil, devicePeekZone.contains(NSEvent.mouseLocation) else { return nil }
        if isSwipeUp(event) {
            deviceHoverTask?.cancel()
            deviceHoverTask = nil
            foldPeekAway { devices.dismiss() }
        }
        return true
    }

    /// The announced meeting beside the notch is flicked away into it (spec PV-67); nil when it
    /// is not there.
    private func handleBesideMeetingScroll(_ event: NSEvent) -> Bool? {
        guard settings.noticesBeside, calendar.announcement != nil else { return nil }
        guard wingsPeekZone.contains(NSEvent.mouseLocation) else { return false }
        if isSwipeUp(event) { foldPeekAway { calendar.dismissAnnouncement() } }
        return true
    }
}

// MARK: - Join from the row (spec K-8k)

extension NotchController {
    /// Join opens the meeting and folds its row away, as a swipe up would; the countdown stays.
    func joinFromRow(_ event: CalendarEvent) {
        calendar.join(event)
        suppressIndicatorHover = true
        withAnimation(NotchView.quickAnimation) {
            calendar.dismissAnnouncement()
            setHoveredIndicator(nil)
        }
    }
}

// MARK: - Notification card buttons (spec E-12)

extension NotchController {
    func closeNotificationCard() {
        collapse()
    }

    func clearAllNotifications() {
        notifications.clearAll()
        collapse()
    }
}

// MARK: - App badges (spec B-6)

extension NotchController {
    /// A right click on a badge opens its notifications in the notch (spec B-6b): Beeper's and
    /// Google Chat's their own tab, any other app's unopened notifications under All.
    func showNotifications(for badge: BadgeItem) {
        guard settings.isEnabled(.notifications) else {
            badges.open(badge.app)
            return
        }
        noteEdgeOrigin(badge: badge.id)
        if let tab = BadgeApp.chatTab(for: badge.app) {
            openChatTab(tab)
            return
        }
        // Gmail read from Mail: its own tab (spec GM-7).
        if notifications.mail.isActive, NotificationService.isGmailApp(badge.app) {
            openChatTab(.mail)
            return
        }
        notifications.clearPeek()
        setHoveredBadge(nil)
        // The filter is in place before the panel and the list appear.
        notifications.setFocus(bundleID: badge.app.bundleID, name: badge.app.name, count: BadgeTracker.count(badge.label))
        expand(fromEdge: true)
        model.notificationsTab = .all
        model.select(.notifications)
    }
}

// MARK: - Layout
