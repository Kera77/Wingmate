import SwiftUI

extension NotchView {
    /// The earlier notice's row under the shown one (spec E-30).
    var secondNoticeHeight: CGFloat {
        shownNotice != nil && notices.second != nil && !settings.noticesBeside ? NotificationService.secondRowHeight : 0
    }

    /// The swiped-down "Claude finished" with its task (spec CN-10).
    var noticeTaskHeight: CGFloat {
        shownNotice != nil && !settings.noticesBeside ? notices.taskRowsHeight : 0
    }

    /// Overdue tasks stay in thin rows under the counter, unless a notice stands there (spec R-26).
    var overdueTasksIndex: Int? {
        guard notices.notice == nil, !settings.noticesBeside else { return nil }
        return indicatorItems.firstIndex { if case .tasks(let count) = $0 { !count.overdue.isEmpty } else { false } }
    }

    /// The pointer is on the recording's dot (spec SH-5b).
    var isRecordingHovered: Bool {
        guard let index = model.hoveredIndicator, indicatorItems.indices.contains(index) else { return false }
        if case .recording = indicatorItems[index] { return true }
        return false
    }

    /// The closed notch's row: badges on the left, indicators on the right, the hovered one's
    /// details below (spec B-4, K-7…K-9). Also above a notification (spec E-24).
    func indicatorRow(
        hoveredIndex: Int?, notice: StickyNotice?, showsBadgeList: Bool = true
    ) -> NotchIndicatorView {
        var row = NotchIndicatorView(
            items: indicatorItems,
            leadTime: calendar.leadTime,
            notchSize: model.rowSize,
            hoveredIndex: hoveredIndex,
            badges: badgeFit.shown,
            hiddenBadges: badgeFit.hidden,
            hidesIcons: badgeFit.hidesIcons,
            hoveredBadge: model.hoveredBadge,
            notice: notice,
            secondNotice: notice == nil || settings.noticesBeside ? nil : notices.second,
            // A click opens the app's notifications in the notch; nothing else (spec B-6c).
            openBadge: showBadgeNotifications,
            // The badges behind the "+" come first in the order (spec B-19).
            moveBadge: { [hidden = badgeFit.hidden] id, index in
                withAnimation(Self.quickAnimation) { badges.moveVisible(id, toVisibleIndex: index + hidden) }
            },
            showBadgeNotifications: { _ in },
            openBadgeChat: openBadgeChat,
            dismiss: dismissIndicator,
            join: { joinedMeeting($0) },
            openTasks: { openModule(.reminders) },
            openStats: { openModule(.stats) },
            batterySamples: { battery.history.samples[$0] ?? [] },
            taskIndicator: tasks,
            badgeRows: { notifications.badgeListRows(for: $0, beeper: beeper) },
            openBadgeApp: { badges.open($0.app) },
            hideBadge: { badge, choice in withAnimation(Self.quickAnimation) { badges.hide(badge.app.bundleID, choice) } }
        )
        row.showsBadgeList = showsBadgeList && model.shownBadge != nil
        (row.folds, row.isBehindModules) = (sideFolds, model.pointedModule != nil)
        row.scale = geometry.indicatorScale
        row.fit(geometry, isPill: isPill)
        (row.endPadding, row.musicGap) = (model.endPadding(items: indicatorItems), model.roundEndGap)
        row.stopRecording = { screenshots.stopRecording() }
        row.recordingHovered = isRecordingHovered
        row.showsNoticeTask = notices.taskRowsHeight > 0 && !settings.noticesBeside
        row.dismissNotice = { withAnimation(Self.quickAnimation) { notices.dismiss() } }
        row.openNotice = { openNotice() }
        row.answerNotice = { choice in withAnimation(Self.quickAnimation) { notices.answer(choice) } }
        row.openTools = openTools
        row.music = music
        row.showsMusicPlayer = model.shownIndicator != nil
        row.stats = stats
        row.usagePopup = notices.sessions.popupShown
        row.showsTaskList = model.shownIndicator != nil
        row.expandSession = { id in withAnimation(Self.quickAnimation) { notices.sessions.expandedID = id } }
        row.releaseSessions = releaseSessionsAfterFold
        row.openSession = openSessionFromRow
        row.newTask = newTaskFromRow
        row.removeSession = { session in withAnimation(Self.quickAnimation) { notices.sessions.removeFromNotch(session) } }
        return row
    }

    /// After the fold: a row reopening mid-fold would jump the closing drop-down (spec N-42).
    func releaseSessionsAfterFold() {
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(400))
            if model.shownIndicator == nil { notices.sessions.releaseHeldHeight() }
        }
    }

    /// The tasks drop-down's "New task": the module opens, its field ready (spec R-40).
    func newTaskFromRow() {
        DiagnosticsLog.append("focus", "new task: from the drop-down")
        // The list the drop-down shows gets the new task (spec R-46).
        reminders.newTaskListID = tasks.selectedGroup?.listID
        reminders.focusesNewTask = true
        reminders.newTaskOnTop = true
        openModule(.reminders)
        model.pin(by: .reminders) // Unpinned again by Enter (spec R-44, R-45).
    }

    /// A session's row clicked: its drop-down closes and its app comes forward (spec CS-10).
    func openSessionFromRow(_ session: ClaudeSession) {
        withAnimation(Self.quickAnimation) {
            model.hoveredIndicator = nil
            if notices.sessions.popupShown { notices.sessions.closePopup() }
        }
        openClaudeSession(session)
    }

    /// An indicator's X.
    func dismissIndicator(_ item: IndicatorItem) {
        withAnimation(Self.quickAnimation) {
            model.hoveredIndicator = nil
            switch item {
            case .meeting(let event, _): calendar.dismissIndicator(event)
            // The pop-up for new sessions closes; otherwise hidden until the next 10 % (spec CS-7).
            case .sessions: notices.sessions.closePopup()
            case .usage: claudeUsage.dismissIndicator()
            case .working: break
            case .battery(let device, _): battery.dismissWarning(for: device)
            case .tasks: tasks.hide()
            case .stats: stats.dismissWarnings()
            case .music, .recording, .tools, .teams, .cleaner, .focus: break
            case .watch: ScreenWatchService.shared.watches.forEach { ScreenWatchService.shared.stop($0.id) }
            }
        }
    }

    /// A new Claude Code session drops the sessions down, unless a notice is written there (spec CS-7, CS-28).
    var usagePopupIndex: Int? {
        guard notices.sessions.popupShown, notices.notice == nil else { return nil }
        return indicatorItems.firstIndex { if case .sessions = $0 { true } else { false } }
    }

    /// A hovered badge's list under the row (spec B-10).
    var hoveredBadgeHeight: CGFloat? {
        guard notifications.peek == nil, let id = model.shownBadge,
              let badge = badgeFit.shown.first(where: { $0.id == id })
        else { return nil }
        return IndicatorLayout.badgeDropdownHeight(rows: notifications.badgeListRows(for: badge, beeper: beeper))
    }
}

extension NotchView {
    /// Meeting countdowns and the Claude usage beside the closed notch.
    var indicatorItems: [IndicatorItem] {
        let items = IndicatorItem.items(
            meetings: calendarIndicator.events, usage: claudeUsage.notchLimits(sessionsPopup: notices.sessions.popupShown),
            sessions: notices.sessions.notchSessions(), codexDeploy: notices.sessions.ringDeploy(for: .chatgpt),
            working: chatIndicator.isWorking,
            lowBatteries: battery.warnings, tasks: tasks.shown,
            music: musicIndicator.glance, stats: statsIndicator.slotValues, recording: screenshots.recording,
            tools: ToolsService.shared.glance, teams: TeamsService.shared.indicator, cleaner: CleanerService.shared.notchGlance,
            focus: FocusModeService.shared.active, watch: ScreenWatchService.shared.glance
        )
        let unfolded = IndicatorItem.unfoldingUsage(
            items, hovered: model.shownIndicator, wings: settings.noticesBeside, toolsBeside: settings.toolsControlsBeside,
            sessionFocus: model.hoveredSessionProject
        )
        let popup = notices.sessions.popupShown ? notices.sessions.popupProject : nil
        let room = model.rightUnfolded ? nil : model.rightRoom
        return IndicatorItem.fittingSessions(IndicatorItem.focusingPopup(unfolded, on: popup), room: room)
    }

    /// The module strip under the Wings: resting on an icon switches the Wings to it (spec MS-8).
    var stripHoverSwitch: ((FeatureID) -> Void)? {
        guard model.isPreview else { return nil }
        return { [model] feature in
            withAnimation(NotchController.animation) { model.showWings(of: feature) }
        }
    }

    /// Resting on an icon of the strip under the closed notch opens it (spec MS-7), not under the Wings.
    var stripHoverOpenDelay: Double? {
        settings.moduleStripHover && !model.isPreview ? settings.moduleStripHoverDelay : nil
    }

    /// From the Tools' hover controls: the module on the shown tab (spec TM-19).
    /// The muted microphone and Keep Awake open the quick toggles instead (spec QT-9).
    func openTools(_ tab: ToolsTab?) {
        guard let tab else { return openQuickToggles() }
        ToolsSettings.shared.tab = tab
        openModule(.tools)
    }
}

extension NotchIndicatorView {
    /// Its rings and capsules stay inside the row (spec D-31, D-79).
    mutating func fit(_ geometry: NotchGeometry, isPill: Bool) {
        ringDiameter = geometry.ringDiameter(isPill: isPill)
        capsuleHeight = geometry.capsuleHeight(isPill: isPill)
        if geometry.isNotchlessMac { levelRing = ringDiameter }
    }
}
