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
    static func unfoldingUsage(_ items: [IndicatorItem], hovered: Int?, wings: Bool, toolsBeside: Bool? = nil) -> [IndicatorItem] {
        guard let hovered, items.indices.contains(hovered) else { return items }
        var unfolded = items
        switch items[hovered] {
        // With the session's icon after it the usage drops down: unfolding would push the icon from under the pointer (CL-30).
        case .usage(let limits, false) where wings && !items.contains(where: { if case .sessions = $0 { true } else { false } }):
            unfolded[hovered] = .usage(limits, unfolded: true)
        case .meeting(let event, false) where wings: unfolded[hovered] = .meeting(event, unfolded: true)
        case .battery(let device, false) where wings: unfolded[hovered] = .battery(device, unfolded: true)
        // The session's text, beside the notch and in the drop-down mode alike (spec CS-32).
        case .sessions(let sessions, false, let codex): unfolded[hovered] = .sessions(sessions, unfolded: true, codex: codex)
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
    /// The icon and the time ("4:59" or "1:04:59"), "+N", and the microphone and cup icons.
    static func toolsWidth(_ glance: ToolsGlance) -> CGFloat {
        var width: CGFloat = 4
        if let clock = glance.clock {
            let sample = clock.seconds(at: Date()) >= 3600 ? "0:00:00" : "00:00"
            let font = NSFont.monospacedDigitSystemFont(ofSize: 11, weight: .semibold)
            width += 13 + 4 + ceil((sample as NSString).size(withAttributes: [.font: font]).width) + 4
            if glance.more > 0 { width += textWidth("+\(glance.more)", size: 10, weight: .semibold) + 4 }
        }
        if glance.micMuted { width += 16 }
        if glance.awake { width += 16 }
        if glance.awake, glance.awakeUntil != nil { width += awakeLeftWidth + 3 }
        return width + 2
    }

    /// The hover controls right of the time, and the arrow that opens the module (spec TM-19).
    static func toolsUnfoldWidth(_ glance: ToolsGlance) -> CGFloat {
        CGFloat(glance.controls.count + (glance.showsOpenArrow ? 1 : 0)) * (toolsControlSize + toolsControlSpacing) + 4
    }

    static let toolsControlSize: CGFloat = 20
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

    /// "Resets today 14:30" of the fullest limit, beside the ring (spec PV-58).
    static func usageResetText(_ limits: [UsageLimit], now: Date = Date()) -> String {
        let nearest = limits.filter { !$0.isWeekly }.max { $0.utilization < $1.utilization }
        // With several accounts the nearest one's name comes first (spec CL-13).
        let name = nearest?.account.map { $0 + " · " } ?? ""
        // The weekly limit of the same account after it (spec CL-16).
        let weekly = limits.first { $0.isWeekly && $0.account == nearest?.account }
            .map { " · Week \(Int($0.utilization.rounded()))%" } ?? ""
        // A session not yet started has no reset time: its real share, not a warning.
        guard let reset = nearest?.resetsAt else {
            return name + "Session \(Int((nearest?.utilization ?? 0).rounded()))%" + weekly
        }
        return name + (name.isEmpty ? "Resets " : "resets ") + UsageAlerts.resetText(reset, now: now) + weekly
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

extension IndicatorLayout {
    /// The AI pill's frames along the row, from the usage's start (spec CL-29, CL-31): one round all
    /// the rings, or with a session one per other AI's ring and one round the last ring and the session.
    static func pillFrames(rings: Int, usageWidth: CGFloat, session: CGFloat) -> [ClosedRange<CGFloat>] {
        let end = usageWidth + (usageWidth > 0 && session > 0 ? spacing : 0) + session
        guard end > 0 else { return [] }
        guard session > 0, rings > 1 else { return [-2...(end + 2)] }
        // Each own frame a point inside its slot, so the frames stay apart.
        var slots: [CGFloat] = [0]
        for index in 1..<rings {
            let x: CGFloat = ringSlotWidth + CGFloat(index - 1) * extraRingWidth
            slots.append(x)
        }
        var frames: [ClosedRange<CGFloat>] = []
        for index in 0..<(rings - 1) {
            let left: CGFloat = index == 0 ? -2 : slots[index] + 1
            let right: CGFloat = slots[index + 1] - 1
            frames.append(left...right)
        }
        let last: CGFloat = slots[rings - 1] + 1
        frames.append(last...(end + 2))
        return frames
    }
}

extension IndicatorLayout {
    /// The shared outline's ends from the usage's start (spec CL-31): the centre of Claude's ring
    /// (the last one) and of the session's state; without usage both are the session's.
    static func outlineEnds(rings: Int, usageWidth: CGFloat, session: CGFloat) -> ClosedRange<CGFloat> {
        let state = usageWidth + (usageWidth > 0 ? spacing : 0) + session - ringSlotWidth / 2
        guard rings > 0, usageWidth > 0 else { return state...state }
        let ring = rings == 1 ? ringSlotWidth / 2 : ringsWidth(rings) - extraRingWidth / 2
        return ring...state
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
        guard let deploy = session.deploy, deploy.isOnRing(now: now) else { return session.state.title }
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

    /// The Claude session's part of the AI pill: its icon and unfolded text, not a Codex pill (spec CL-29).
    static func claudePillWidth(_ item: IndicatorItem) -> CGFloat {
        guard case .sessions(let sessions, let unfolded, let codex) = item,
              IndicatorItem.currentSession(sessions) != nil else { return 0 }
        return sessionGlanceWidth(sessions, unfolded: unfolded, codex: codex) - (codex == nil ? 0 : extraRingWidth)
    }

    /// The Claude session's deploy, shown on the AI pill's outline (spec CL-29).
    static func claudeDeploy(_ item: IndicatorItem) -> DeployProgress? {
        guard case .sessions(let sessions, _, _) = item else { return nil }
        return IndicatorItem.sessionRings(sessions, codex: nil).first?.deploy
    }

    /// The rings, and the text while unfolded (spec CL-25, CS-32).
    static func sessionGlanceWidth(
        _ sessions: [ClaudeSession], unfolded: Bool = false, codex: DeployProgress? = nil, now: Date = Date()
    ) -> CGFloat {
        let rings = IndicatorItem.sessionRings(sessions, codex: codex, now: now)
        guard !rings.isEmpty else { return 0 }
        let text = unfolded ? textWidth(sessionsGlanceText(sessions, codex: codex, now: now), size: 10, weight: .semibold) + 2 : 0
        return ringsWidth(rings.count) + text
    }
}

extension IndicatorItem {
    /// The current Claude session's ring, then a Codex deploy's (spec CL-25, CL-27).
    static func sessionRings(_ sessions: [ClaudeSession], codex: DeployProgress?, now: Date = Date()) -> [SessionGlanceCapsule.Ring] {
        let claude = currentSession(sessions, now: now).map {
            SessionGlanceCapsule.Ring(state: $0.state, deploy: $0.deploy.flatMap { $0.isOnRing(now: now) ? $0 : nil })
        }
        return (claude.map { [$0] } ?? []) + (codex.map { [SessionGlanceCapsule.Ring(deploy: $0)] } ?? [])
    }
}
