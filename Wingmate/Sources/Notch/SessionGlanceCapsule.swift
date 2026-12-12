import SwiftUI

/// The sessions in the AI pill, right of the usage (spec CL-29, CL-57): each is a half circle coming out
/// from behind its left neighbour, with its state's icon in its colour, during a deploy its steps ("3/7")
/// with a mark per step on its right half circle. A Codex deploy is one more after them (CL-27).
/// Hovered, the text unfolds to the right (CS-32).
struct SessionGlanceCapsule: View {
    /// One part: a Claude Code session's state, or only a deploy (Codex's).
    struct Ring: Equatable {
        var state: ClaudeSession.State?
        var deploy: DeployProgress?
        /// Done, but not deployed yet (spec CS-34).
        var awaitsDeploy = false
        /// Its text unfolds on hover (spec CL-36).
        var isCurrent = false
    }

    let rings: [Ring]
    /// Rings behind the "+" (spec CL-36).
    var hidden = 0
    let text: String
    let unfolded: Bool
    /// The frame's height: a countdown's (spec CL-33).
    var diameter: CGFloat = IndicatorLayout.capsuleHeight
    let now: Date
    /// Comes out from behind the usage's capsule before it (spec CL-57), else closed on the left.
    var joinsUsage = false

    /// The failed deploy whose red dots a hover has taken away (spec CL-31).
    @State private var seenFailure: Date?

    var body: some View {
        // The deploy's marks leave by themselves: the lines beside them close up with them.
        TimelineView(.periodic(from: .now, by: rings.contains { $0.deploy != nil } ? 1 : 60)) { context in
            HStack(spacing: 0) {
                ForEach(Array(rings.enumerated()), id: \.offset) { index, ring in
                    let marks = shownMarks(ring, now: context.date)
                    segment(ring)
                        .background {
                            AIPillSegment(
                                radius: diameter / 2, behind: index > 0 || joinsUsage,
                                clear: index > 0 && shownMarks(rings[index - 1], now: context.date) > 0 ? DeployDots.gap : 0,
                                marks: marks
                            )
                            .fill(AIPillFrame.color)
                        }
                }
                if hidden > 0 {
                    more.background {
                        AIPillSegment(
                            radius: diameter / 2, behind: true,
                            clear: rings.last.map { shownMarks($0, now: context.date) > 0 } == true ? DeployDots.gap : 0
                        )
                        .fill(AIPillFrame.color)
                    }
                }
            }
        }
        .fixedSize()
        .padding(.leading, joinsUsage ? -IndicatorLayout.usageJoin : 1)
        .help(text)
        .onChange(of: unfolded) { _, hovered in
            if hovered, let deploy = rings.compactMap(\.deploy).first(where: { $0.phase(now: now) == .failed }) {
                seenFailure = deploy.started
            }
        }
    }

    /// Its text is out to the right; the frame closes after it (spec CL-33).
    private func isOpen(_ ring: Ring) -> Bool { ring.isCurrent && unfolded && rings.count == 1 && hidden == 0 }

    /// How many of the deploy's marks stand in place of the right half circle; 0: the grey line.
    private func shownMarks(_ ring: Ring, now: Date) -> Int {
        guard let deploy = ring.deploy, !isOpen(ring),
              DeployDots.isShown(deploy, now: now, seen: seenFailure == deploy.started) else { return 0 }
        return deploy.lines(now: now).filter { !$0.isRun }.count
    }

    /// From the neighbour's line to its own, as wide as what it holds (spec CL-57).
    private func segment(_ ring: Ring) -> some View {
        HStack(spacing: 0) {
            label(ring)
                .foregroundStyle(tint(ring))
                .frame(width: IndicatorLayout.segmentWidth(ring, now: now), height: diameter)
            if isOpen(ring) {
                Text(text)
                    .font(.notch(size: Self.textSize, weight: .semibold))
                    .foregroundStyle(tint(ring))
                    .lineLimit(1)
                    .fixedSize()
                    .padding(.trailing, Self.textEnd)
                    .transition(.opacity)
            }
        }
        .overlay(alignment: .trailing) {
            if let deploy = ring.deploy, !isOpen(ring) {
                DeployDots(deploy: deploy, diameter: diameter + AIPillFrame.lineWidth, seen: seenFailure == deploy.started)
                    .offset(x: AIPillFrame.lineWidth / 2)
            }
        }
    }

    /// "+2 ›", the last half circle (spec CL-36, CL-57).
    private var more: some View {
        HStack(spacing: 2) {
            Text("+\(hidden)").numericTransition()
                .font(.notch(size: 11, weight: .semibold, design: .rounded))
                .monospacedDigit()
            Image(systemName: "chevron.right").font(.notch(size: 8, weight: .bold))
        }
        .foregroundStyle(Color.white.level(0.85))
        .frame(width: IndicatorLayout.moreSegmentWidth(hidden), height: diameter)
        .help("\(hidden) more session\(hidden == 1 ? "" : "s")")
    }

    /// The unfolded text's size, and the room after it so the frame's round end stays clear of it (spec CL-33).
    static let textSize: CGFloat = 11
    static let textEnd: CGFloat = 8

    /// The running deploy's step count, else the state's icon; Working's three dots are drawn,
    /// as the `ellipsis` glyph sits off centre.
    @ViewBuilder private func label(_ ring: Ring) -> some View {
        let symbol = symbol(ring)
        if let deploy = ring.deploy, let steps = Self.steps(deploy, now: now) {
            Text(steps)
                .font(.notch(size: 11, weight: .semibold, design: .rounded))
                .monospacedDigit()
                .fixedSize()
        } else if symbol == "ellipsis" {
            // 16 points wide, like a badge's icon (spec CL-56).
            HStack(spacing: 2) { ForEach(0..<3, id: \.self) { _ in Circle().frame(width: 4, height: 4) } }
        } else {
            Image(systemName: symbol).font(.notch(size: IndicatorLayout.symbolSize, weight: .semibold))
        }
    }

    /// "3/7" while a deploy runs (spec CL-29).
    static func steps(_ deploy: DeployProgress, now: Date) -> String? {
        guard deploy.phase(now: now) == .deploying, deploy.step > 0, deploy.stepCount > 0 else { return nil }
        return "\(deploy.step)/\(deploy.stepCount)"
    }

    /// Done is green: the tick stays two minutes after the work (spec CL-27).
    private func tint(_ ring: Ring) -> Color {
        if let phase = ring.deploy?.phase(now: now) { return phase.color }
        let state = ring.state ?? .ready
        // Not the green tick of a finished deploy (spec CS-34).
        if ring.awaitsDeploy, [.ready, .finished].contains(state) { return .white }
        return state == .ready ? .green : ClaudeSessionStateCapsule.color(state)
    }

    private func symbol(_ ring: Ring) -> String {
        switch ring.deploy?.phase(now: now) {
        case .deploying: return "shippingbox.fill"
        case .deployed: return "checkmark.seal.fill"
        case .failed: return "xmark.octagon.fill"
        case .stalled: return "hourglass"
        case nil: break
        }
        switch ring.state ?? .ready {
        case .working: return "ellipsis"
        case .asks: return "questionmark"
        case .needsYou: return "hand.raised.fill"
        case .ready, .finished: return ring.awaitsDeploy ? "shippingbox" : "checkmark"
        case .background: return "moon.zzz.fill"
        }
    }
}

/// The AI pill's line: a countdown's (spec CL-33).
enum AIPillFrame {
    static let lineWidth: CGFloat = 2
    static let color = Color.white.level(0.14)

    /// The radius the deploy's dots run on, for a circle of the given size: the frame's line (spec CL-31).
    static func ringRadius(inner: CGFloat) -> CGFloat { inner / 2 - lineWidth / 2 }
}

/// The top and bottom line between two AIs' usage capsules, which touch (spec CL-34): both stand a point
/// inside their places. Filled, not stroked: the lines stop where the capsules' round ends begin, so the
/// see-through grey never lies twice.
struct AIPillBridge: Shape {
    let radius: CGFloat

    func path(in rect: CGRect) -> Path {
        let end = rect.minX + 1 + radius, start = rect.minX - 1 - radius
        let style = StrokeStyle(lineWidth: AIPillFrame.lineWidth)
        var lines = Path(), ends = Path()
        for y in [rect.midY - radius, rect.midY + radius] {
            lines.move(to: CGPoint(x: start, y: y))
            lines.addLine(to: CGPoint(x: end, y: y))
        }
        for x in [start, end] {
            ends.addEllipse(in: CGRect(x: x - radius, y: rect.midY - radius, width: 2 * radius, height: 2 * radius))
        }
        return lines.strokedPath(style).subtracting(ends.strokedPath(style))
    }

    static var betweenUsages: some View {
        AIPillBridge(radius: IndicatorLayout.capsuleHeight / 2).fill(AIPillFrame.color)
    }
}

/// A session's frame (spec CL-57), from its left neighbour's line (the rect's left edge) to its own half
/// circle (the right edge), in the usage's line. Filled, not stroked: what the neighbour covers is cut
/// off, so the see-through grey never lies twice.
struct AIPillSegment: Shape {
    let radius: CGFloat
    /// Behind a capsule or another session; else it closes with a half circle of its own.
    var behind: Bool
    /// Room left beside the neighbour's deploy marks.
    var clear: CGFloat = 0
    /// Deploy marks in place of the right half circle; the lines stop before them.
    var marks = 0

    func path(in rect: CGRect) -> Path {
        let top = rect.midY - radius, bottom = rect.midY + radius
        let start = behind ? rect.minX - radius : rect.minX + radius
        let end = max(rect.maxX - radius, start)
        var line = Path()
        if marks > 0 {
            let stop = max(end - DeployDots.overhang(count: marks, radius: radius) - DeployDots.gap / 2, start)
            line.move(to: CGPoint(x: stop, y: bottom))
            line.addLine(to: CGPoint(x: start, y: bottom))
            if behind {
                line.move(to: CGPoint(x: start, y: top))
            } else {
                addLeftEnd(to: &line, x: start, y: rect.midY)
            }
            line.addLine(to: CGPoint(x: stop, y: top))
        } else {
            line.move(to: CGPoint(x: start, y: top))
            line.addLine(to: CGPoint(x: end, y: top))
            line.addArc(
                center: CGPoint(x: end, y: rect.midY), radius: radius, startAngle: .degrees(-90), endAngle: .degrees(90), clockwise: false
            )
            line.addLine(to: CGPoint(x: start, y: bottom))
            if !behind { addLeftEnd(to: &line, x: start, y: rect.midY) }
        }
        let frame = line.strokedPath(StrokeStyle(lineWidth: AIPillFrame.lineWidth))
        guard behind else { return frame }
        let reach = radius + AIPillFrame.lineWidth / 2 + clear
        return frame.subtracting(Path(ellipseIn: CGRect(x: start - reach, y: rect.midY - reach, width: 2 * reach, height: 2 * reach)))
    }

    private func addLeftEnd(to path: inout Path, x: CGFloat, y: CGFloat) {
        path.addArc(center: CGPoint(x: x, y: y), radius: radius, startAngle: .degrees(90), endAngle: .degrees(270), clockwise: false)
    }
}
