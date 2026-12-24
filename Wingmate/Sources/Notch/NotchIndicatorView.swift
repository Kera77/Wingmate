import SwiftUI

/// Shown beside the closed notch (spec K-7…K-9, CL-6): icons on the left; on the right meeting
/// countdowns, whose outline shows the time left and runs down clockwise, and the Claude usage,
/// whose outline fills as the limit is used. The hovered one's details are written below.
struct NotchIndicatorView: View {
    let items: [IndicatorItem]
    let leadTime: TimeInterval
    let notchSize: CGSize
    let hoveredIndex: Int?
    /// Apps with unread notifications, at the far left (spec B-4).
    var badges: [BadgeItem] = []
    /// Badges behind the "+" (spec B-8).
    var hiddenBadges = 0
    /// No icons left of the notch: the badges need the room (spec B-19).
    var hidesIcons = false
    var hoveredBadge: String?
    /// Written under the row while no indicator's details are open (spec CN-1).
    var notice: StickyNotice?
    /// The earlier notice, in a compact row under it (spec E-30).
    var secondNotice: StickyNotice?
    /// The notice's task and answer under it (spec CN-10).
    var showsNoticeTask = false
    var openBadge: (BadgeItem) -> Void = { _ in }
    var moveBadge: (String, Int) -> Void = { _, _ in }
    var showBadgeNotifications: (BadgeItem) -> Void = { _ in }
    /// A line of a badge's drop-down: that chat opens in the notch, ready to answer (spec B-10f).
    var openBadgeChat: (BadgeItem, BadgeNotificationRow) -> Void = { _, _ in }
    /// Hides an indicator (spec K-8e, CL-6).
    let dismiss: (IndicatorItem) -> Void
    /// Opens the meeting's link (spec K-8g).
    var join: (CalendarEvent) -> Void = { _ in }
    /// Opens the Reminders module (spec R-10).
    var openTasks: () -> Void = {}
    var newTask: () -> Void = {} // The drop-down's "New task" (spec R-40).
    /// Closes the notice under the notch (spec CN-5b).
    var dismissNotice: () -> Void = {}
    var openNotice: () -> Void = {}
    /// A button of Claude Code's question or permission (spec CQ-5).
    var answerNotice: (String) -> Void = { _ in }
    /// Opens the System module from its warning (spec SY-10).
    var openStats: () -> Void = {}
    /// Opens the Tools module on a tab from the hover controls (spec TM-19).
    var openTools: (ToolsTab?) -> Void = { _ in }
    /// A device's battery history, drawn small in its hover label (spec BT-6).
    var batterySamples: (String) -> [BatterySample] = { _ in [] }
    /// The tasks under the counter's drop-down, and checking one off (spec R-12).
    /// The tasks counter's drop-down reads its lists from here (spec R-17).
    var taskIndicator: TaskIndicator?
    /// A hovered badge's notifications, and opening the app (spec B-10).
    var badgeRows: (BadgeItem) -> [BadgeNotificationRow] = { _ in [] }
    var openBadgeApp: (BadgeItem) -> Void = { _ in }
    var hideBadge: (BadgeItem, BadgeHide.Choice) -> Void = { _, _ in }
    var showsBadgeList = true // off over a notification pop-up (spec E-24)
    /// The cover is hovered: its player drops down, not only the track's name (spec MU-2, MU-4).
    var showsMusicPlayer = false
    /// Stops a screen recording (spec SH-5).
    var stopRecording: () -> Void = {}
    /// The recording's dot is hovered: it grows into a stop button (spec SH-5b).
    var recordingHovered = false
    /// The cover's progress and the stats' numbers (spec MU-3, SY-7).
    var music: MusicService?
    var stats: StatsService?
    /// The usage dropped down by itself for a new Claude Code session (spec CS-7).
    var usagePopup = false
    /// The tasks counter is hovered: its list drops down, not the overdue rows (spec R-26).
    var showsTaskList = true
    /// A click on a session's row brings its app forward (spec CS-10).
    var openSession: (ClaudeSession) -> Void = { _ in }
    /// Hovering a session row shows more of it (spec CS-13).
    var expandSession: (String?) -> Void = { _ in }
    var releaseSessions: () -> Void = {}
    /// A session's X in the drop-down takes it away (spec CL-39).
    var removeSession: (ClaudeSession) -> Void = { _ in }

    /// The usage ring's size: smaller in a pill, so it stays inside it (spec D-31).
    var ringDiameter: CGFloat = LevelRing.size
    /// The outlined capsules' height and the round rings' size, smaller in a thin row (spec D-79).
    var capsuleHeight = IndicatorLayout.capsuleHeight
    var levelRing = LevelRing.size
    var endPadding = IndicatorLayout.padding
    var musicGap = IndicatorLayout.padding
    @Environment(\.displayScale) private var displayScale

    static let lineWidth: CGFloat = 2
    var scale: CGFloat = 1 // The row drawn larger beside a tall physical notch (spec N-62).

    /// Sides folded to a white line beside the menu bar (spec B-18).
    var folds = SideFolds.none
    var isBehindModules = false // The pointer is on the pill's modules (spec D-75).

    private var layout: IndicatorLayout {
        var layout = IndicatorLayout(items: items, badges: badges, overflow: hiddenBadges > 0, hidesIcons: hidesIcons)
        layout.folds = folds
        layout.endPadding = endPadding
        layout.musicGap = musicGap
        return layout
    }

    private var meetings: [CalendarEvent] {
        items.compactMap { if case .meeting(let event, _) = $0 { event } else { nil } }
    }

    /// Every second only while something counts seconds (a meeting, a recording, a hover label);
    /// otherwise the row is redrawn rarely.
    private var tickInterval: TimeInterval {
        let counts = hoveredIndex != nil || items.contains { item in
            switch item {
            case .meeting, .recording, .tools, .teams: true
            default: false
            }
        }
        return counts ? 1 : 15
    }

    var body: some View {
        TimelineView(.periodic(from: .now, by: tickInterval)) { context in
            VStack(spacing: 0) {
                HStack(spacing: 0) {
                    leftSide(now: context.date).steppedBack(isBehindModules, towards: .trailing)
                    Color.clear.frame(width: notchSize.width / scale)
                    Group {
                        if folds.right {
                            FoldHint().frame(width: layout.baseRightWidth)
                        } else if !items.isEmpty {
                            capsules(now: context.date)
                        }
                    }
                    .steppedBack(isBehindModules, towards: .leading)
                }
                .frame(height: notchSize.height / scale)
                .environment(\.displayScale, displayScale * scale) // Drawn at the larger resolution, sharp (N-63).
                .scaleEffect(scale) // Drawn in its own points, shown larger beside a tall notch (spec N-62).
                .frame(width: (layout.baseLeftWidth + layout.baseRightWidth) * scale + notchSize.width, height: notchSize.height)

                if let hoveredIndex, items.indices.contains(hoveredIndex) {
                    label(for: items[hoveredIndex], now: context.date)
                } else if showsBadgeList, let badge = badges.first(where: { $0.id == hoveredBadge }) {
                    BadgeDropdown(
                        rows: badgeRows(badge), openNotifications: { openBadgeChat(badge, $0) }, openApp: { openBadgeApp(badge) },
                        hide: { hideBadge(badge, $0) }
                    )
                } else if let notice {
                    noticeLabel(notice)
                    if showsNoticeTask { noticeDropDown(notice) }
                    if let secondNotice {
                        // No X on it either (spec E-51).
                        PeekSecondRowView(row: .notice(secondNotice), app: nil, content: nil)
                            .frame(height: NotificationService.secondRowHeight)
                            .transition(.dropReveal)
                    }
                }
            }
        }
    }

    // MARK: - Row

    /// From the left: the music, the app badges, then the icons (spec B-4, MU-22).
    @ViewBuilder
    private func leftSide(now: Date) -> some View {
        if folds.left {
            FoldHint().frame(width: layout.baseLeftWidth)
        } else if layout.baseLeftWidth > 0 {
            HStack(spacing: IndicatorLayout.badgeSpacing) {
                if let slot = layout.musicSlot, let music, case .music(let glance) = items[slot] {
                    MusicCoverCapsule(service: music, glance: glance, height: capsuleHeight)
                        .frame(width: IndicatorLayout.ringSlotWidth)
                        .hoverLook(hoveredIndex, is: slot, grows: false)
                }
                if hiddenBadges > 0 { OverflowChip(count: hiddenBadges) }
                if !badges.isEmpty {
                    NotchBadgesView(
                        badges: badges, hoveredID: hoveredBadge, now: now, open: openBadge,
                        showNotifications: showBadgeNotifications, move: moveBadge
                    )
                }
                if !layout.iconSlots.isEmpty { icons(now: now) }
            }
            .padding(.leading, layout.startPadding)
            .padding(.trailing, IndicatorLayout.padding)
            .frame(width: layout.baseLeftWidth)
        }
    }

    /// Icons from the notch outwards: the meeting icon (camera if any meeting has a link), then
    /// the Claude icon.
    private func icons(now: Date) -> some View {
        HStack(spacing: IndicatorLayout.spacing) {
            ForEach(Array(layout.iconSlots.enumerated().reversed()), id: \.offset) { offset, slot in
                icon(for: items[slot], now: now)
                    .frame(width: layout.iconWidths[offset], height: IndicatorLayout.iconHeight)
                    // The meeting's icon never dims (spec K-8l).
                    .hoverLook(hoveredIndex, is: slot, dims: !items[slot].isMeeting, grows: items[slot].growsOnHover)
            }
        }
    }

    @ViewBuilder
    private func icon(for item: IndicatorItem, now: Date) -> some View {
        switch item {
        case .meeting(let first, _):
            let color = Self.color(for: CalendarAgenda.status(of: first, now: now, leadTime: leadTime).phase)
            Image(systemName: meetings.contains { $0.meetingURL != nil } ? "video.fill" : "calendar")
                .font(.notch(size: 15, weight: .semibold))
                .foregroundStyle(color)
        case .battery(let device, _):
            BatteryDeviceIcon(kind: device.kind, size: 14)
        case .usage, .sessions:
            // No icon: the rings are enough (spec CL-21); the sessions stand beside them (CS-27).
            EmptyView()
        case .working:
            // Always white (spec CL-6).
            BrandGlyphView(glyph: .claude, size: 16)
        case .recording(let state):
            // Left of the notch, as wide as its time and sound icons (spec SH-5c, SH-38).
            RecordingSlot(since: state.since, sound: state.sound, now: now, isHovered: recordingHovered, stop: stopRecording)
        case .music, .tasks, .stats, .tools, .teams, .cleaner, .focus, .watch:
            // At the far left (spec MU-22), or only on the right (spec R-10, SY-7, TM-3, MT-6, TT-13).
            EmptyView()
        }
    }

    private func capsules(now: Date) -> some View {
        HStack(spacing: IndicatorLayout.spacing) {
            // Left-only items (the cover) have no capsule.
            ForEach(Array(items.enumerated()).filter { $0.element.slotWidth > 0 }, id: \.element.id) { index, item in
                capsule(for: item, now: now)
                    .hoverLook(hoveredIndex, is: index, grows: item.growsOnHover)
            }
        }
        .padding(.leading, IndicatorLayout.padding)
        .frame(width: layout.baseRightWidth, alignment: .leading)
    }

    @ViewBuilder
    private func capsule(for item: IndicatorItem, now: Date) -> some View {
        switch item {
        case .meeting(let event, let unfolded):
            meetingCapsule(item, event: event, unfolded: unfolded, now: now)
        case .usage, .sessions:
            aiCapsule(item, now: now)
        case .working:
            WorkingDots()
                .frame(width: IndicatorLayout.ringSlotWidth, height: LevelRing.size)
        case .battery(let device, let unfolded):
            batteryCapsule(item, device: device, unfolded: unfolded)
        case .tasks(let count):
            TasksCounter(count: count, width: item.slotWidth, open: openTasks)
        case .stats:
            if let stats { StatsSlot(service: stats, indicator: stats.indicator) }
        case .tools, .teams, .cleaner, .focus, .watch:
            controlsCapsule(item, now: now)
        case .music, .recording:
            // Left of the notch (spec MU-22, SH-5c).
            EmptyView()
        }
    }

    /// One countdown-like capsule per AI shown, side by side (spec CL-20): its outline fills
    /// clockwise with the usage (spec CL-33); white digits until 70 % (CL-22).
    func usageNumbers(_ used: [Double]) -> some View {
        HStack(spacing: 0) {
            ForEach(Array(used.enumerated()), id: \.offset) { index, value in
                let level = UsageLevel(utilization: value)
                let slot = index == 0 ? IndicatorLayout.ringSlotWidth : IndicatorLayout.extraRingWidth
                Text(LevelRing.label(for: value / 100))
                    .font(.notch(size: 11, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(UsageLevelStyle.color(level, normal: .white))
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .frame(width: slot - 2, height: capsuleHeight)
                    .background(ClockwiseCapsule().stroke(AIPillFrame.color, lineWidth: Self.lineWidth))
                    .overlay(
                        ClockwiseCapsule()
                            .trim(from: 0, to: min(max(value / 100, 0), 1))
                            .stroke(Self.color(for: level).opacity(0.9), style: StrokeStyle(lineWidth: Self.lineWidth, lineCap: .round))
                    )
                    .frame(width: slot, height: ringDiameter)
                    // Joined to the AI's capsule before it (spec CL-34).
                    .background { if index > 0 { AIPillBridge(radius: capsuleHeight / 2).fill(AIPillFrame.color) } }
            }
        }
    }

    func capsule(text: String, color: Color, trim: ClosedRange<Double>) -> some View {
        Text(text)
            .font(.notch(size: 11, weight: .semibold, design: .rounded))
            .monospacedDigit()
            .foregroundStyle(color)
            .frame(width: IndicatorLayout.slotWidth, height: capsuleHeight)
            .background(ClockwiseCapsule().stroke(Color.white.level(0.14), lineWidth: Self.lineWidth))
            .overlay(
                ClockwiseCapsule()
                    .trim(from: trim.lowerBound, to: trim.upperBound)
                    .stroke(color.opacity(0.9), style: StrokeStyle(lineWidth: Self.lineWidth, lineCap: .round))
            )
    }
}

extension NotchIndicatorView {
    // MARK: - Hover label

    @ViewBuilder
    private func label(for item: IndicatorItem, now: Date) -> some View {
        switch item {
        case .meeting(let event, false):
            meetingLabel(for: event, now: now)
        case .usage(_, false), .sessions:
            aiLabel(item, now: now)
        case .battery(let device, false):
            batteryLabel(device, item: item)
        // Unfolded beside the notch, nothing drops down (spec PV-58, PV-69).
        case .meeting(_, true), .usage(_, true), .battery(_, true):
            EmptyView()
        case .tasks(let count):
            tasksLabel(count, item: item)
        case .music(let glance):
            musicLabel(glance)
        case .recording, .cleaner:
            // Nothing drops down: the dot itself becomes Stop, the Cleaner's tick opens it (spec SH-5b, TT-13).
            EmptyView()
        case .tools, .teams, .focus, .watch:
            controlsLabel(item, now: now)
        case .stats:
            statsLabel(item)
        case .working:
            HStack(spacing: 7) {
                Text("Claude is working on your question…")
                    .font(.notch(size: 12, weight: .semibold))
                    .foregroundStyle(.white)
                Spacer()
            }
            .padding(.horizontal, 12)
            .frame(height: IndicatorLayout.labelHeight - 4)
        }
    }

    /// Name and time of the hovered meeting.
    private func meetingLabel(for event: CalendarEvent, now: Date) -> some View {
        let status = CalendarAgenda.status(of: event, now: now, leadTime: leadTime)
        let start = event.start.formatted(date: .omitted, time: .shortened)
        let end = event.end.formatted(date: .omitted, time: .shortened)
        let phase = status.phase == .ongoing ? "in progress" : "starting"
        return HStack(spacing: 6) {
            Circle()
                .fill(event.color.color)
                .frame(width: 6, height: 6)
            Text(event.title)
                .font(.notch(size: 12, weight: .semibold))
                .foregroundStyle(.white)
                .lineLimit(1)
            // The calendar's own blue, as in the day view (spec K-5c, K-8j).
            Text("\(start)–\(end) · \(phase)")
                .font(.notch(size: 11))
                .monospacedDigit()
                .foregroundStyle(CalendarStyle.eventTime)
                .lineLimit(1)
                .layoutPriority(1)
            Spacer(minLength: 8)
            // Left of the X, for meetings with a link (spec K-8g).
            if event.meetingURL != nil {
                JoinButton { join(event) }
                    .help("Join the meeting")
                    .accessibilityLabel("Join the meeting")
            }
            dismissButton(for: .meeting(event), help: "Hide this countdown")
        }
        .padding(.horizontal, 12)
        .frame(height: IndicatorLayout.labelHeight - 4)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// Always at the right edge (spec K-8e).
    func dismissButton(for item: IndicatorItem, help: String) -> some View {
        Button {
            dismiss(item)
        } label: {
            Image(systemName: "xmark.circle.fill")
                .font(.notch(size: 13))
                .foregroundStyle(Color.white.level(0.55))
                .contentShape(Circle())
        }
        .buttonStyle(.notch)
        .help(help)
    }

    static func color(for phase: EventStatus.Phase) -> Color {
        switch phase {
        case .upcoming: Color.yellow
        case .imminent: Color.red
        case .ongoing: Color(red: 0.45, green: 0.78, blue: 1)
        }
    }

    static func color(for level: UsageLevel) -> Color {
        UsageLevelStyle.color(level, normal: ClaudeUsageView.blue)
    }
}
