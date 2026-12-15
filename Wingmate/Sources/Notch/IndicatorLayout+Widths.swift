import AppKit
import SwiftUI

// MARK: - Widths of the recording and of the unfolded items (spec SH-5c, PV-69)

extension IndicatorItem {
    var isRecording: Bool {
        if case .recording = self { return true }
        return false
    }

    /// Width of the item's icon left of the notch.
    var iconWidth: CGFloat {
        if case .recording(let state) = self { return IndicatorLayout.recordingWidth(since: state.since, sound: state.sound) }
        return IndicatorLayout.iconWidth
    }

    var isMeeting: Bool {
        if case .meeting = self { return true }
        return false
    }

    /// Only the still icons grow on hover; countdowns, AI rings and other live items do not (spec N-66).
    var growsOnHover: Bool {
        switch self {
        case .battery, .tasks, .tools, .cleaner, .focus, .watch: true
        default: false
        }
    }
}

extension IndicatorLayout {
    /// The dot and "12:34" (or "1:02:03" after an hour) with room to spare, so the notch never
    /// cuts the time (spec SH-5c).
    /// A speaker and a microphone after the time, when they are recorded too (spec SH-38).
    static func recordingWidth(
        since: Date, sound: RecordingSound = .init(systemAudio: false, microphone: false), now: Date = Date()
    ) -> CGFloat {
        let sample = now.timeIntervalSince(since) >= 3600 ? "0:00:00" : "00:00"
        let font = NSFont.monospacedDigitSystemFont(ofSize: 11, weight: .semibold)
        let text = (sample as NSString).size(withAttributes: [.font: font]).width
        let icons = CGFloat([sound.systemAudio, sound.microphone].filter(\.self).count)
        return 18 + 4 + ceil(text) + 4 + icons * (RecordingSlot.soundIconWidth + 3)
    }
}

// MARK: - Unfolded beside the notch (spec PV-69)

extension IndicatorLayout {
    /// "10:00–10:30 · starting", the name (at most 200 pt), Join and the X right of the countdown.
    static func meetingUnfoldWidth(for event: CalendarEvent) -> CGFloat {
        let title = min(textWidth(event.title, size: 12, weight: .semibold), 200)
        let time = textWidth(meetingTimeText(event, phase: "in progress"), size: 11, weight: .regular)
        let join: CGFloat = event.meetingURL != nil ? 54 + 6 : 0
        return 6 + title + 6 + time + 6 + join + 15 + 6
    }

    /// The name and the X right of the ring.
    static func batteryUnfoldWidth(for device: BatteryDevice) -> CGFloat {
        6 + min(textWidth(device.name, size: 12, weight: .semibold), 180) + 6 + 15 + 6
    }

    static func meetingTimeText(_ event: CalendarEvent, phase: String) -> String {
        let start = event.start.formatted(date: .omitted, time: .shortened)
        let end = event.end.formatted(date: .omitted, time: .shortened)
        return "\(start)–\(end) · \(phase)"
    }

    /// The widest "what is left" beside the Keep Awake cup (spec KA-5).
    static var awakeLeftWidth: CGFloat {
        let font = NSFont.monospacedDigitSystemFont(ofSize: 10, weight: .semibold)
        return ["00:00", "59m"].map { ceil(($0 as NSString).size(withAttributes: [.font: font]).width) }.max() ?? 0
    }

    static func textWidth(_ text: String, size: CGFloat, weight: NSFont.Weight) -> CGFloat {
        ceil((text as NSString).size(withAttributes: [.font: NSFont.systemFont(ofSize: size, weight: weight)]).width)
    }
}

// MARK: - Unfolding beside the notch (spec PV-58, PV-69)

extension IndicatorItem {
    /// Beside the notch the hovered AI ring, countdown or low battery unfolds to the right
    /// instead of dropping down (spec PV-58, PV-69).
    /// The Tools' controls widen sideways in Wings mode as well (spec TM-19): `toolsBeside`.
    static func unfoldingUsage(
        _ items: [IndicatorItem], hovered: Int?, wings: Bool, toolsBeside: Bool? = nil, sessionFocus: String? = nil
    ) -> [IndicatorItem] {
        guard let hovered, items.indices.contains(hovered) else { return items }
        var unfolded = items
        switch items[hovered] {
        // Beside a session too: the session's frame moves aside, the pointer stays on the usage (spec CL-33).
        case .usage(let limits, false) where wings:
            unfolded[hovered] = .usage(limits, unfolded: true)
        case .meeting(let event, false) where wings: unfolded[hovered] = .meeting(event, unfolded: true)
        case .battery(let device, false) where wings: unfolded[hovered] = .battery(device, unfolded: true)
        // The session's text, beside the notch and in the drop-down mode alike (spec CS-32).
        case .sessions(let sessions, false, let codex, _, _):
            unfolded[hovered] = .sessions(sessions, unfolded: true, codex: codex, focus: sessionFocus)
        // The Tools' controls (spec TM-19).
        case .tools(var glance) where (toolsBeside ?? wings) && !glance.unfolded && !glance.controls.isEmpty:
            glance.unfolded = true
            unfolded[hovered] = .tools(glance)
        default: return items
        }
        return unfolded
    }
}

// MARK: - The Tools (spec TM-3, QT-5)

extension IndicatorLayout {
    /// The icon and the time ("4:59" or "1:04:59"), "+N", and the microphone and cup icons, with
    /// a point on either side like a ring's (spec N-61).
    static func toolsWidth(_ glance: ToolsGlance) -> CGFloat {
        var width: CGFloat = 4
        if let clock = glance.clock {
            let sample = clock.seconds(at: Date()) >= 3600 ? "0:00:00" : "00:00"
            let font = NSFont.monospacedDigitSystemFont(ofSize: 11, weight: .semibold)
            width += toolsIconWidth + 4 + ceil((sample as NSString).size(withAttributes: [.font: font]).width) + 4
            if glance.more > 0 { width += textWidth("+\(glance.more)", size: 10, weight: .semibold) + 4 }
        }
        if glance.micMuted { width += toolsIconWidth + 4 }
        if glance.awake { width += toolsIconWidth + 4 }
        if glance.awake, glance.awakeUntil != nil { width += awakeLeftWidth + 4 }
        // The parts' spacing counted one too many, and the point on either side.
        return max(width - 6, 0)
    }

    /// The hover controls right of the time, and the arrow that opens the module (spec TM-19).
    static func toolsUnfoldWidth(_ glance: ToolsGlance) -> CGFloat {
        let buttons = CGFloat(glance.controls.count + (glance.showsOpenArrow ? 1 : 0)) * (toolsControlSize + toolsControlSpacing)
        // The Keep Awake length after the Stop button (spec KA-20).
        guard glance.clock == nil, let length = glance.awakeLength else { return buttons + 4 }
        return buttons + 4 + textWidth(length, size: 11, weight: .regular) + toolsControlSpacing + 4
    }

    /// The right side's icons: as large as a badge's symbol, in the notch and in a pill (spec CL-56).
    static let symbolSize: CGFloat = BadgeItem.symbolSize
    static let toolsControlSize: CGFloat = 20
    /// The countdown's, microphone's and Keep Awake's icon (spec CL-56).
    static let toolsIconWidth: CGFloat = 18
    static let toolsControlSpacing: CGFloat = 4
}

// MARK: - The usage's rings and reset (spec CL-20, PV-58)

extension IndicatorLayout {
    /// A ring per AI shown (spec CL-20).
    static func ringsWidth(_ count: Int) -> CGFloat {
        ringSlotWidth + CGFloat(max(count - 1, 0)) * extraRingWidth
    }

    /// A ring (`LevelRing.size`) and a gap.
    static let extraRingWidth: CGFloat = 30
}

extension IndicatorItem {
    /// The fullest session of each AI shown, Claude's first, Gemini's last: one ring each (spec CL-20, AI-49).
    static func usageRings(_ limits: [UsageLimit]) -> [Double] {
        let sessions = limits.filter { !$0.isWeekly }
        let rings = AIProvider.metered.compactMap { owner in sessions.filter { $0.provider == owner }.map(\.utilization).max() }
        return rings.isEmpty ? [0] : rings
    }

    /// The rings in the AI pill: with a session beside it Claude's goes last, next to its session (spec CL-31).
    static func pillRings(_ limits: [UsageLimit], claudeLast: Bool) -> [Double] {
        let rings = usageRings(limits)
        guard claudeLast, let index = usageRingProviders(limits).firstIndex(of: .claude), rings.count > 1 else { return rings }
        var others = rings
        let claude = others.remove(at: index)
        return others + [claude]
    }

    /// Whose each ring is, in `usageRings`' order (spec CL-23).
    static func usageRingProviders(_ limits: [UsageLimit]) -> [AIProvider] {
        let sessions = limits.filter { !$0.isWeekly }
        let found = AIProvider.metered.filter { owner in sessions.contains { $0.provider == owner } }
        return found.isEmpty ? [.claude] : found
    }

    /// "Session 42% · Week 18% · resets 14:30" of the fullest limit, beside the usage (spec PV-58, CL-33).
    static func usageResetText(_ limits: [UsageLimit], now: Date = Date()) -> String {
        let nearest = limits.filter { !$0.isWeekly }.max { $0.utilization < $1.utilization }
        // With several accounts the nearest one's name comes first (spec CL-13).
        let name = nearest?.account.map { $0 + " · " } ?? ""
        // The weekly limit of the same account after it (spec CL-16).
        let weekly = limits.first { $0.isWeekly && $0.account == nearest?.account }
            .map { " · Week \(Int($0.utilization.rounded()))%" } ?? ""
        // A session not yet started has no reset time.
        let reset = nearest?.resetsAt.map { " · resets " + UsageAlerts.resetText($0, now: now) } ?? ""
        return name + "Session \(Int((nearest?.utilization ?? 0).rounded()))%" + weekly + reset
    }
}

/// Capsule outline that starts at the top centre and runs clockwise, so trimming its start
/// makes the line disappear clockwise.
struct ClockwiseCapsule: Shape {
    func path(in rect: CGRect) -> Path {
        let radius = min(rect.height, rect.width) / 2
        var path = Path()
        path.move(to: CGPoint(x: rect.midX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX - radius, y: rect.minY))
        path.addArc(
            center: CGPoint(x: rect.maxX - radius, y: rect.midY), radius: radius,
            startAngle: .degrees(-90), endAngle: .degrees(90), clockwise: false
        )
        path.addLine(to: CGPoint(x: rect.minX + radius, y: rect.maxY))
        path.addArc(
            center: CGPoint(x: rect.minX + radius, y: rect.midY), radius: radius,
            startAngle: .degrees(90), endAngle: .degrees(270), clockwise: false
        )
        path.closeSubpath()
        return path
    }
}

// MARK: - The current session beside the ring (spec CS-27)

extension IndicatorItem {
    /// The session shown beside the ring: one running a deploy, else one at work, else the newest.
    static func currentSession(_ sessions: [ClaudeSession], now: Date = Date()) -> ClaudeSession? {
        sessions.first { $0.deploy?.isOnRing(now: now) == true } ?? sessions.first { $0.isAtWork(now: now) } ?? sessions.first
    }
}

extension IndicatorLayout {
    /// The longest a deploy step's name may be beside the ring.
    static let sessionStepLimit = 26

    /// "Working", or a deploy's "5/7 CI and release build" (spec CS-27).
    /// counted: with the "5/7" in front; in the pill it already stands in place of the icon (spec CL-29).
    static func sessionGlanceText(_ session: ClaudeSession, now: Date = Date(), counted: Bool = true) -> String {
        guard let deploy = session.deploy, deploy.isOnRing(now: now) else {
            return session.awaitsDeploy ? ClaudeSession.notDeployedTitle : session.state.title
        }
        return deployGlanceText(deploy, now: now, counted: counted)
    }

    static func deployGlanceText(_ deploy: DeployProgress, now: Date = Date(), counted: Bool = true) -> String {
        guard deploy.phase(now: now) == .deploying, deploy.step > 0 else { return deploy.phase(now: now).title }
        let name = deploy.stepNames.indices.contains(deploy.step - 1) ? deploy.stepNames[deploy.step - 1] : "Step \(deploy.step)"
        let short = name.count > sessionStepLimit ? name.prefix(sessionStepLimit - 1) + "…" : Substring(name)
        return deploy.stepCount > 0 && counted ? "\(deploy.step)/\(deploy.stepCount) \(short)" : String(short)
    }

    /// The Claude session's text, else the Codex deploy's (spec CL-27).
    static func sessionsGlanceText(_ sessions: [ClaudeSession], codex: DeployProgress?, now: Date = Date()) -> String {
        if let session = IndicatorItem.currentSession(sessions, now: now) { return sessionGlanceText(session, now: now, counted: false) }
        return codex.map { "ChatGPT · " + deployGlanceText($0, now: now, counted: false) } ?? ""
    }

    /// The rings, and the text while unfolded (spec CL-25, CS-32).
    static func sessionGlanceWidth(
        _ sessions: [ClaudeSession], unfolded: Bool = false, codex: DeployProgress? = nil, limit: Int? = nil, now: Date = Date()
    ) -> CGFloat {
        let all = IndicatorItem.sessionRings(sessions, codex: codex, now: now)
        let rings = IndicatorItem.shownRings(all, limit: limit)
        guard !rings.isEmpty else { return 0 }
        // With several rings nothing unfolds beside them: each ring drops its own session down (spec CL-37).
        let text = unfolded && all.count == 1
            ? textWidth(sessionsGlanceText(sessions, codex: codex, now: now), size: SessionGlanceCapsule.textSize, weight: .semibold)
                + SessionGlanceCapsule.textEnd
            : 0
        let more = rings.count < all.count ? moreSegmentWidth(all.count - rings.count) : 0
        // A point on each side, as around the usage's capsule.
        return rings.reduce(0) { $0 + segmentWidth($1, now: now) } + text + more + 2
    }

    /// From the neighbour's line to its own: what it holds, 4 points on each side and the line (spec CL-57).
    /// A deploy has room for its longest count from the start, so the row stands still while it runs.
    static func segmentWidth(_ ring: SessionGlanceCapsule.Ring, now: Date = Date()) -> CGFloat {
        guard let deploy = ring.deploy, SessionGlanceCapsule.steps(deploy, now: now) != nil else { return iconSegmentWidth }
        let digits = String(repeating: "0", count: String(deploy.stepCount).count)
        return max(textWidth("\(digits)/\(digits)", size: 11, weight: .semibold) + segmentMargins, iconSegmentWidth)
    }

    /// "+2 ›" (spec CL-36).
    static func moreSegmentWidth(_ count: Int) -> CGFloat {
        textWidth("+\(count)", size: 11, weight: .semibold) + 8 + segmentMargins
    }

    /// An icon as large as a badge's (spec CL-56).
    static let iconSegmentWidth: CGFloat = BadgeItem.iconSize + segmentMargins
    private static let segmentMargins: CGFloat = 2 * 4 + AIPillFrame.lineWidth
    /// From the sessions' place back to the line of the usage's capsule before it: the gap and a point (spec CL-57).
    static let usageJoin: CGFloat = spacing + 1

    /// Each item's width; the sessions start at the usage's line, not at their own place (spec CL-57).
    static func slotWidths(_ items: [IndicatorItem]) -> [CGFloat] {
        var widths = items.map(\.slotWidth)
        if let index = IndicatorItem.sessionsJoinedToUsage(items) { widths[index] -= usageJoin + 1 }
        return widths
    }
}

extension IndicatorItem {
    /// The sessions' index when the usage stands right before them, not unfolded (spec CL-34, CL-57).
    static func sessionsJoinedToUsage(_ items: [IndicatorItem]) -> Int? {
        let shown = items.indices.filter { items[$0].slotWidth > 0 }
        guard let place = shown.firstIndex(where: { if case .sessions = items[$0] { true } else { false } }), place > 0,
              case .usage(_, false) = items[shown[place - 1]] else { return nil }
        return shown[place]
    }
}

extension IndicatorItem {
    /// The sessions' projects in list order: one ring each (spec CL-40).
    static func projects(_ sessions: [ClaudeSession]) -> [String] {
        var seen = Set<String>()
        return sessions.map(\.project).filter { seen.insert($0).inserted }
    }

    /// A ring for every project with Claude sessions, then a Codex deploy's (spec CL-25, CL-27, CL-36,
    /// CL-40). A project's ring shows its leading session (as `currentSession` picks it); the current
    /// session's ring (else the Codex one) carries the unfolded text.
    static func sessionRings(_ sessions: [ClaudeSession], codex: DeployProgress?, now: Date = Date()) -> [SessionGlanceCapsule.Ring] {
        let current = currentSession(sessions, now: now)?.project
        let claude = projects(sessions).compactMap { project -> SessionGlanceCapsule.Ring? in
            let own = sessions.filter { $0.project == project }
            guard let lead = currentSession(own, now: now) else { return nil }
            return SessionGlanceCapsule.Ring(
                state: lead.state, deploy: lead.deploy.flatMap { $0.isOnRing(now: now) ? $0 : nil },
                awaitsDeploy: own.contains(where: \.awaitsDeploy), isCurrent: project == current
            )
        }
        return claude + (codex.map { [SessionGlanceCapsule.Ring(deploy: $0, isCurrent: current == nil)] } ?? [])
    }

    /// The hovered ring's project alone, else every session (spec CL-37, CL-40).
    static func focused(_ sessions: [ClaudeSession], on project: String?) -> [ClaudeSession] {
        let own = sessions.filter { $0.project == project }
        return own.isEmpty ? sessions : own
    }

    /// The project of the ring `offset` points into the sessions' slot, all rings shown; nil past
    /// the Claude rings (a Codex ring) (spec CL-37, CL-40). `joined`: the first one starts at the usage's line.
    static func project(atRingOffset offset: CGFloat, in sessions: [ClaudeSession], joined: Bool = false, now: Date = Date()) -> String? {
        var end = joined ? -IndicatorLayout.usageJoin : 1
        for (project, ring) in zip(projects(sessions), sessionRings(sessions, codex: nil, now: now)) {
            end += IndicatorLayout.segmentWidth(ring, now: now)
            if offset <= end { return project }
        }
        return nil
    }

    /// The drop-down a new session opened shows only that session's project (spec CL-41).
    static func focusingPopup(_ items: [IndicatorItem], on project: String?) -> [IndicatorItem] {
        guard let project else { return items }
        return items.map { item in
            guard case .sessions(let sessions, let unfolded, let codex, let limit, nil) = item else { return item }
            return .sessions(sessions, unfolded: unfolded, codex: codex, limit: limit, focus: project)
        }
    }

    /// The first `limit` rings, the current one always among them (spec CL-36).
    static func shownRings(_ rings: [SessionGlanceCapsule.Ring], limit: Int?) -> [SessionGlanceCapsule.Ring] {
        guard let limit, limit < rings.count else { return rings }
        var kept = Array(rings.indices.prefix(max(limit, 1)))
        if let current = rings.firstIndex(where: \.isCurrent), !kept.contains(current) { kept[kept.count - 1] = current }
        return kept.map { rings[$0] }
    }

    /// Too many rings for the room right of the notch: the last ones wait behind a "+", as the
    /// badges on the left do (spec CL-36, B-8). Hovered, the side unfolds with every ring.
    static func fittingSessions(_ items: [IndicatorItem], room: CGFloat?) -> [IndicatorItem] {
        guard let room, let index = items.firstIndex(where: { if case .sessions(_, false, _, _, _) = $0 { true } else { false } }),
              case .sessions(let sessions, _, let codex, _, let focus) = items[index],
              IndicatorLayout(items: items).unfoldedRightWidth > room else { return items }
        var fitted = items
        for limit in stride(from: sessionRings(sessions, codex: codex).count - 1, through: 1, by: -1) {
            fitted[index] = .sessions(sessions, codex: codex, limit: limit, focus: focus)
            if IndicatorLayout(items: fitted).unfoldedRightWidth <= room { break }
        }
        // Even one ring too wide: the side folds to its line as before (spec B-18).
        return fitted
    }
}

extension IndicatorItem {
    /// The music, at the far left (spec MU-22).
    static func musicSlot(for items: [IndicatorItem]) -> Int? {
        items.firstIndex { if case .music = $0 { true } else { false } }
    }

    /// The slot of each icon left of the notch, from the notch outwards.
    static func iconSlots(for items: [IndicatorItem]) -> [Int] {
        var slots: [Int] = []
        // The recording's dot and time right next to the notch (spec SH-5c).
        if let recording = items.firstIndex(where: \.isRecording) { slots.append(recording) }
        // No meeting or working Claude icon: their capsules on the right are enough (spec K-41).
        // Every low device has its own icon.
        slots += items.indices.filter { items[$0].isBattery }
        return slots
    }
}
