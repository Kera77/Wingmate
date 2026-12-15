import AppKit
import SwiftUI

/// Something shown beside the closed notch: a meeting countdown, or the Claude usage (spec
/// K-7, CL-6).
enum IndicatorItem: Identifiable, Equatable {
    /// Unfolded: beside the notch the hovered countdown widens to the right with the name, the
    /// time, Join and an X (spec PV-69).
    case meeting(CalendarEvent, unfolded: Bool = false)
    /// All usage limits; the capsule shows the fullest one. Unfolded: in Wings mode the hovered
    /// ring widens to the right with the reset time and an X (spec PV-58).
    case usage([UsageLimit], unfolded: Bool = false)
    /// The Claude Code sessions: a ring each, all of them in the drop-down (spec CS-27, CS-28, CL-36);
    /// hovered, the current one's text unfolds (spec CS-32); a Codex deploy's ring (CL-27).
    /// `limit`: the most rings that fit, the rest behind a "+" (nil: all). `focus`: the hovered
    /// ring's session, the only one in the drop-down (spec CL-37; nil: all).
    case sessions([ClaudeSession], unfolded: Bool = false, codex: DeployProgress? = nil, limit: Int? = nil, focus: String? = nil)
    /// Claude is writing an answer in the chat (spec CC-4).
    case working
    /// A device whose battery is low (spec BT-3).
    /// Unfolded: the name, the time left and an X right of the ring (spec PV-69).
    case battery(BatteryDevice, unfolded: Bool = false)
    /// Today's or the open tasks (spec R-10).
    case tasks(TaskCount)
    /// Spotify's cover with the track's progress (spec MU-2).
    case music(MusicIndicator.Glance)
    /// CPU, memory, network speed (this many of them) or a warning (spec SY-7, SY-8).
    case stats(Int)
    /// A screen recording since this time; its details have Stop (spec SH-5).
    case recording(ScreenRecordingState)
    /// A timer, the pomodoro or the stopwatch, the muted microphone, Keep Awake (spec TM-3, QT-5).
    case tools(ToolsGlance)
    /// A Teams meeting in the web Teams: the microphone and the time since it started (spec MT-6).
    case teams(TeamsMeeting, since: Date)
    /// The Cleaner moving files to the Trash, then its tick (spec TT-13).
    case cleaner(CleanerService.NotchGlance)
    /// The active macOS Focus, at the far right (spec FC-4).
    case focus(FocusModeService.Active)
    /// Areas of the screen being watched (spec WA-4).
    case watch(ScreenWatchService.Glance)

    var id: String {
        switch self {
        case .meeting(let event, _): "meeting-\(event.id)"
        case .usage: "claude-usage"
        case .sessions: "claude-sessions"
        case .working: "claude-working"
        case .battery(let device, _): "battery-\(device.id)"
        case .tasks: "tasks"
        case .music: "music"
        case .stats: "stats"
        case .recording: "recording"
        case .tools: "tools"
        case .teams: "teams"
        case .cleaner: "cleaner"
        case .focus: "focus"
        case .watch: "watch"
        }
    }

    var isClaude: Bool {
        switch self {
        case .usage, .working, .sessions: true
        case .meeting, .battery, .tasks, .music, .stats, .recording, .tools, .teams, .cleaner, .focus, .watch: false
        }
    }

    /// Hovering these opens their module instead of writing details (spec SY-7). The cover drops
    /// its player down under the row instead (spec MU-2); the Tools show their controls (spec TM-19).
    var opensModule: FeatureID? {
        switch self {
        case .stats: .stats
        default: nil
        }
    }

    var isBattery: Bool {
        if case .battery = self { true } else { false }
    }

    /// Width of the item's place right of the notch: a countdown capsule, or the usage ring.
    var slotWidth: CGFloat {
        switch self {
        case .meeting(let event, let unfolded):
            IndicatorLayout.slotWidth + (unfolded ? IndicatorLayout.meetingUnfoldWidth(for: event) : 0)
        case .usage(let limits, let unfolded):
            IndicatorLayout.ringsWidth(IndicatorItem.usageRings(limits).count)
                + (unfolded ? IndicatorLayout.usageUnfoldWidth(for: limits) : 0)
        case .working: IndicatorLayout.ringSlotWidth
        case .sessions(let list, let unfolded, let codex, let limit, _):
            IndicatorLayout.sessionGlanceWidth(list, unfolded: unfolded, codex: codex, limit: limit)
        case .battery(let device, let unfolded):
            IndicatorLayout.batterySlotWidth + (unfolded ? IndicatorLayout.batteryUnfoldWidth(for: device) : 0)
        case .tasks(let count): count.count > 9 ? IndicatorLayout.tasksSlotWidth + 7 : IndicatorLayout.tasksSlotWidth
        // Only on the left, at the far end (spec MU-22).
        case .music: 0
        case .stats(let values): IndicatorLayout.statsWidth(values: values)
        // Left of the notch, as wide as its time (spec SH-5c).
        case .recording: 0
        case .tools(let glance):
            IndicatorLayout.toolsWidth(glance) + (glance.unfolded ? IndicatorLayout.toolsUnfoldWidth(glance) : 0)
        case .teams(_, let since): IndicatorLayout.teamsWidth(since: since)
        case .cleaner: IndicatorLayout.ringSlotWidth
        case .focus: IndicatorLayout.focusSlotWidth
        case .watch(let glance): IndicatorLayout.watchWidth(glance)
        }
    }

    /// Height of the hover label below the notch.
    var labelHeight: CGFloat {
        switch self {
        // Unfolded beside the notch, nothing drops down (spec PV-69).
        case .meeting(_, true), .battery(_, true): 0
        // The Tools' controls drop down, or widen beside the notch (spec TM-19).
        case .tools(let glance): glance.unfolded ? 0 : IndicatorLayout.labelHeight
        case .meeting, .working, .battery, .teams, .focus: IndicatorLayout.labelHeight
        case .watch(let glance): CGFloat(glance.count) * (IndicatorLayout.labelHeight - 4) + 4
        // Shown only with a warning: the warning and the five busiest apps (spec SY-10, SY-14).
        case .stats: IndicatorLayout.labelHeight + IndicatorLayout.warningProcessRows * StatsProcessRow.height + 4
        // Nothing drops down; the dot itself becomes Stop (spec SH-5b). Hovering the Cleaner's tick opens it (spec TT-13).
        case .recording, .cleaner: 0
        case .music: IndicatorLayout.musicDropdownHeight
        // The tasks drop down under their header (spec R-12).
        case .tasks(let count):
            IndicatorLayout.labelHeight + (count.isSplit ? IndicatorLayout.taskPickerExtra : 0)
                // The rows, then the "+ New task" (spec R-40).
                + CGFloat(min(count.rows, IndicatorLayout.taskRows) + 1) * IndicatorLayout.taskRowHeight + 6
        // Unfolded beside the notch, nothing drops down (spec PV-58).
        case .usage(_, true): 0
        case .usage(let limits, false): IndicatorLayout.usageLabelHeight(limits, [])
        case .sessions(let sessions, _, _, _, let focus): IndicatorLayout.usageLabelHeight([], IndicatorItem.focused(sessions, on: focus))
        }
    }

    /// Without hover: the overdue tasks' thin rows under the counter (spec R-26); else the same.
    var restingLabelHeight: CGFloat {
        if case .tasks(let count) = self, !count.overdue.isEmpty { return IndicatorLayout.overdueHeight }
        return labelHeight
    }

    /// The cover at the far left (spec MU-22); on the right the tasks next to it, the others, and the
    /// usage ring and the sessions at the far right (spec CS-29, CS-30).
    static func items(
        meetings: [CalendarEvent], usage: [UsageLimit]?, sessions: [ClaudeSession] = [], codexDeploy: DeployProgress? = nil,
        working: Bool = false, lowBatteries: [BatteryDevice] = [], tasks: TaskCount? = nil,
        music: MusicIndicator.Glance? = nil, stats: Int? = nil, recording: ScreenRecordingState? = nil,
        tools: ToolsGlance? = nil, teams: (TeamsMeeting, Date)? = nil, cleaner: CleanerService.NotchGlance? = nil,
        focus: FocusModeService.Active? = nil, watch: ScreenWatchService.Glance? = nil, now: Date = Date()
    ) -> [IndicatorItem] {
        // A countdown ending within a minute comes right after the meetings, else at the end (spec TM-4).
        let soon = tools?.clock?.endsSoon(at: now) == true
        let toolsItem = tools.map { [IndicatorItem.tools($0)] } ?? []
        return (recording.map { [.recording($0)] } ?? [])
            + (music.map { [.music($0)] } ?? []) + (tasks.map { [.tasks($0)] } ?? [])
            + (teams.map { [.teams($0.0, since: $0.1)] } ?? [])
            + meetings.map { .meeting($0) } + (soon ? toolsItem : [])
            + lowBatteries.map { .battery($0) } + (stats.map { [.stats($0)] } ?? [])
            + (soon ? [] : toolsItem) + (cleaner.map { [.cleaner($0)] } ?? [])
            + (watch.map { [.watch($0)] } ?? [])
            + (focus.map { [.focus($0)] } ?? []) + (working ? [.working] : [])
            + (usage.map { [.usage($0)] } ?? [])
            + (sessions.isEmpty && codexDeploy == nil ? [] : [.sessions(deploysFirst(sessions), codex: codexDeploy)])
    }

    /// The sessions with a deploy right after the usage, the others after them (spec CL-38).
    static func deploysFirst(_ sessions: [ClaudeSession]) -> [ClaudeSession] {
        sessions.filter { $0.deploy != nil } + sessions.filter { $0.deploy == nil }
    }
}

/// Where the indicators sit beside the closed notch: icons on the left, capsules on the right.
/// The two sides have their own widths, so the black area is asymmetric (spec K-7). Shared by
/// the view and the hover hit test.
struct IndicatorLayout: Equatable {
    static let slotWidth: CGFloat = 46
    /// The AI usage is a ring without text (spec CL-6).
    static let ringSlotWidth: CGFloat = 32

    /// The reset time and the X right of the unfolded ring (spec PV-58).
    static func usageUnfoldWidth(for limits: [UsageLimit], now: Date = Date()) -> CGFloat {
        let font = NSFont.systemFont(ofSize: 11, weight: .medium)
        let text = (IndicatorItem.usageResetText(limits, now: now) as NSString).size(withAttributes: [.font: font]).width
        return ceil(text) + usageUnfoldExtras
    }

    /// Gaps, the X and a little slack around the reset text.
    static let usageUnfoldExtras: CGFloat = 4 + 6 + 15 + 6
    /// "18%" in red (spec BT-3).
    static let batterySlotWidth: CGFloat = 30
    /// The checklist icon and a one-digit count, like the menu bar's (spec R-10).
    static let tasksSlotWidth: CGFloat = 34
    /// "C 23%", "M 61%", "↓12M" side by side, with room for a warning dot (spec SY-7).
    static func statsWidth(values: Int) -> CGFloat {
        values == 0 ? 26 : CGFloat(values) * 46 + 8
    }
    /// The player under the row (spec MU-2).
    static let musicDropdownHeight: CGFloat = 128
    /// A new track's cover and name (spec MU-4).
    static let musicAnnounceHeight: CGFloat = 42
    static let iconWidth: CGFloat = 24
    static let iconHeight: CGFloat = 22
    static let capsuleHeight: CGFloat = 20
    static let spacing: CGFloat = 6
    static let padding: CGFloat = 8
    /// Height of a meeting's hover label (spec K-8d).
    static let labelHeight: CGFloat = 26
    /// The busiest apps under a stats warning (spec SY-14).
    static let warningProcessRows: CGFloat = 5
    /// Tasks listed in the counter's drop-down at most; Open shows the rest.
    static let taskRows = 6
    static let taskRowHeight: CGFloat = 22
    /// A thin overdue row under the counter (spec R-26).
    static let overdueRowHeight: CGFloat = 24

    /// The overdue tasks' one thin row (spec R-28).
    static let overdueHeight: CGFloat = overdueRowHeight + 6

    /// The list picker makes the tasks' header taller (spec R-17).
    static let taskPickerExtra: CGFloat = 6
    /// A badge's hover list holds this many notifications at most; more than fit scroll (spec B-10e).
    static let badgeRows = 50
    /// The list grows to five senders with a message each, then scrolls (spec B-10e).
    static let badgeDropdownMaxHeight: CGFloat = 8 + 5 * (badgeSenderHeight + badgeMessageHeight)

    /// The hover list's height under the row; an empty list shows one line and Open.
    static func badgeDropdownHeight(rows: [BadgeNotificationRow]) -> CGFloat {
        min(badgeContentHeight(rows: rows), badgeDropdownMaxHeight)
    }

    /// The whole list's height, scrolled or not.
    static func badgeContentHeight(rows: [BadgeNotificationRow]) -> CGFloat {
        let groups = BadgeNotificationRow.bySender(rows, limit: badgeRows)
        guard !groups.isEmpty else { return 34 }
        // A name line per sender, a line per message (spec B-10b).
        return 8 + CGFloat(groups.count) * badgeSenderHeight + CGFloat(groups.reduce(0) { $0 + $1.rows.count }) * badgeMessageHeight
    }

    static let badgeSenderHeight: CGFloat = 20
    static let badgeMessageHeight: CGFloat = 18
    static let labelWidth: CGFloat = 440
    /// Between two app badges (spec B-4).
    static let badgeSpacing: CGFloat = 8

    /// Width of each place on the right.
    let slotWidths: [CGFloat]
    /// For each icon on the left (from the notch outwards), the place it stands for.
    let iconSlots: [Int]
    /// Each icon's width, in the order of `iconSlots`: the recording's time is wider (spec SH-5c).
    let iconWidths: [CGFloat]
    /// Width of each app badge at the far left, from left to right (spec B-4).
    let badgeWidths: [CGFloat]
    /// The "+" for badges that do not fit beside the menu bar, at the very left (spec B-8).
    let overflowWidth: CGFloat
    static let overflowChipWidth: CGFloat = 34
    /// A folded side's width: only a short white line beside the notch (spec B-18).
    static let foldHintWidth: CGFloat = 9

    /// Sides folded to a white line because they would cover the menu bar (spec B-18).
    var folds = SideFolds.none
    var endPadding = padding // Less when a round end follows the last item (spec CL-59, K-42).
    var musicSlot: Int? // The music's place, at the very left (spec MU-22).
    var musicGap = padding // Outside it: less at a round end.
    /// Beside a tall notch (spec N-62): widths stay in the row's own points, places on screen are multiplied.
    var scale: CGFloat = 1

    /// Number of places on the right.
    var count: Int { slotWidths.count }

    init(count: Int, iconSlots: [Int]? = nil) {
        self.init(slotWidths: Array(repeating: Self.slotWidth, count: max(count, 0)), iconSlots: iconSlots)
    }

    init(
        slotWidths: [CGFloat], iconSlots: [Int]? = nil, iconWidths: [CGFloat]? = nil, badgeWidths: [CGFloat] = [],
        overflow: Bool = false
    ) {
        self.slotWidths = slotWidths
        let slots = slotWidths.isEmpty ? [] : (iconSlots ?? [0])
        self.iconSlots = slots
        self.iconWidths = iconWidths.flatMap { $0.count == slots.count ? $0 : nil }
            ?? Array(repeating: Self.iconWidth, count: slots.count)
        self.badgeWidths = badgeWidths
        self.overflowWidth = overflow ? Self.overflowChipWidth : 0
    }

    /// `hidesIcons`: no icons left of the notch, the badges need the room (spec B-19).
    init(items: [IndicatorItem], badges: [BadgeItem] = [], overflow: Bool = false, hidesIcons: Bool = false) {
        let slots = hidesIcons ? [] : IndicatorItem.iconSlots(for: items)
        self.init(
            slotWidths: Self.slotWidths(items), iconSlots: slots, iconWidths: slots.map { items[$0].iconWidth },
            badgeWidths: badges.map(\.width), overflow: overflow
        )
        musicSlot = hidesIcons ? nil : IndicatorItem.musicSlot(for: items)
    }

    var isEmpty: Bool { count < 1 && badgeWidths.isEmpty && overflowWidth == 0 }

    /// The "+" and the space after it, before the first badge.
    var overflowSpan: CGFloat {
        guard overflowWidth > 0 else { return 0 }
        return overflowWidth + (badgeWidths.isEmpty ? 0 : Self.badgeSpacing)
    }

    /// The icons next to the notch, without margins.
    var iconsWidth: CGFloat {
        guard !iconWidths.isEmpty else { return 0 }
        return iconWidths.reduce(0, +) + CGFloat(iconWidths.count - 1) * Self.spacing
    }

    /// The app badges, without margins.
    var badgesWidth: CGFloat {
        guard !badgeWidths.isEmpty else { return 0 }
        return badgeWidths.reduce(0, +) + CGFloat(badgeWidths.count - 1) * Self.badgeSpacing
    }

    /// Left of the notch: the music, the app badges, then the icons, on screen.
    var leftWidth: CGFloat { baseLeftWidth * scale }
    /// The left side in the row's own points (spec N-62).
    var baseLeftWidth: CGFloat { folds.left ? Self.foldHintWidth : unfoldedLeftWidth }

    /// The left side as wide as everything on it, folded or not.
    var unfoldedLeftWidth: CGFloat {
        let groups = [musicSlot == nil ? 0 : Self.ringSlotWidth, overflowSpan + badgesWidth, iconsWidth].filter { $0 > 0 }
        guard !groups.isEmpty else { return 0 }
        return startPadding + groups.reduce(0, +) + CGFloat(groups.count - 1) * Self.badgeSpacing + Self.padding
    }

    /// Right of the notch: the capsules, on screen.
    var rightWidth: CGFloat { baseRightWidth * scale }
    /// The right side in the row's own points (spec N-62).
    var baseRightWidth: CGFloat { folds.right ? Self.foldHintWidth : unfoldedRightWidth }

    /// The right side as wide as all its capsules, folded or not.
    var unfoldedRightWidth: CGFloat {
        // Items shown only on the left (the cover) take no place on the right.
        let shown = slotWidths.filter { $0 > 0 }
        guard !shown.isEmpty else { return 0 }
        return shown.reduce(0, +) + CGFloat(shown.count - 1) * Self.spacing + Self.padding + endPadding
    }

    func rowWidth(notch: CGSize) -> CGFloat {
        notch.width + leftWidth + rightWidth
    }

    /// Size of the closed notch with the indicators, and with a hover label of the given height.
    func size(notch: CGSize, labelHeight: CGFloat?) -> CGSize {
        guard !isEmpty else { return notch }
        let width = rowWidth(notch: notch)
        // Nothing below the row (an AI ring unfolded sideways, spec PV-58): only the row.
        guard let labelHeight, labelHeight > 0 else { return CGSize(width: width, height: notch.height) }
        return CGSize(width: max(width, Self.labelWidth), height: notch.height + labelHeight)
    }

    /// How far the black area's centre is right of the notch's centre.
    var horizontalOffset: CGFloat {
        (rightWidth - leftWidth) / 2
    }

    /// The black area in global coordinates (AppKit, origin bottom-left).
    func rect(notchRect: CGRect, labelHeight: CGFloat?) -> CGRect {
        let size = size(notch: notchRect.size, labelHeight: labelHeight)
        let centerX = notchRect.midX + horizontalOffset
        return CGRect(x: centerX - size.width / 2, y: notchRect.maxY - size.height, width: size.width, height: size.height)
    }

    /// Horizontal centre of place `index`, right of the notch.
    func center(of index: Int, notchRect: CGRect) -> CGFloat {
        let earlier = slotWidths.prefix(index).filter { $0 > 0 }
        let before = earlier.reduce(0, +) + CGFloat(earlier.count) * Self.spacing
        return notchRect.maxX + (Self.padding + before + slotWidths[index] / 2) * scale
    }

    /// Horizontal centre of icon `index` (0 = next to the notch).
    func iconCenter(_ index: Int = 0, notchRect: CGRect) -> CGFloat {
        let before = iconWidths.prefix(index).reduce(0, +) + CGFloat(index) * Self.spacing
        let width = iconWidths.indices.contains(index) ? iconWidths[index] : Self.iconWidth
        return notchRect.minX - (Self.padding + before + width / 2) * scale
    }

    /// The indicator under a point (global coordinates), if any.
    func slot(at point: CGPoint, notchRect: CGRect) -> Int? {
        guard count >= 1, point.y >= notchRect.minY, point.y <= notchRect.maxY + NotchGeometry.topEdgeTolerance else {
            return nil
        }
        if point.x < notchRect.minX {
            guard !folds.left else { return nil }
            if let musicSlot, let range = musicRange(notchRect: notchRect), range.contains(point.x) { return musicSlot }
            let iconZone = (iconsWidth + Self.padding + (overflowSpan + badgesWidth > 0 ? Self.badgeSpacing / 2 : Self.padding)) * scale
            guard point.x >= notchRect.minX - iconZone else { return nil }
            let nearest = iconSlots.indices.min {
                abs(point.x - iconCenter($0, notchRect: notchRect)) < abs(point.x - iconCenter($1, notchRect: notchRect))
            }
            return nearest.map { iconSlots[$0] }
        }
        guard !folds.right else { return nil }
        return (0..<count).first {
            slotWidths[$0] > 0 && abs(point.x - center(of: $0, notchRect: notchRect)) <= (slotWidths[$0] + Self.spacing) / 2 * scale
        }
    }
}
