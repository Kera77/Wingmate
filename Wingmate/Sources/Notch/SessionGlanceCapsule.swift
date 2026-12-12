import SwiftUI

/// The current session in the AI pill, right of the usage ring (spec CL-29, CL-31): its state's icon
/// in its colour, during a deploy its steps ("3/7") with a mark per step on the right half circle, the pill's end.
/// A Codex deploy gets a small pill of its own after it (CL-27). Hovered, the text unfolds to the right (CS-32).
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
    /// The gap to the usage capsule before it, bridged at the top and bottom (spec CL-34); nil: none.
    var usageGap: CGFloat?

    /// The failed deploy whose red dots a hover has taken away (spec CL-31).
    @State private var seenFailure: Date?

    var body: some View {
        HStack(spacing: 0) {
            ForEach(Array(rings.enumerated()), id: \.offset) { index, ring in
                let open = ring.isCurrent && unfolded && rings.count == 1 && hidden == 0
                let slot = index == 0 ? IndicatorLayout.ringSlotWidth : IndicatorLayout.extraRingWidth
                let dots = ring.deploy != nil && !open
                HStack(spacing: 0) {
                    part(ring, slot: slot, dots: dots)
                        .frame(width: slot, height: diameter)
                        // In the middle of its frame, which starts further in after another one (spec CL-52).
                        .offset(x: index == 0 ? 0 : AIPillFrame.ringGap / 2)
                    if open {
                        Text(text)
                            .font(.notch(size: Self.textSize, weight: .semibold))
                            .foregroundStyle(tint(ring))
                            .lineLimit(1)
                            .fixedSize()
                            .padding(.leading, 2)
                            .padding(.trailing, Self.textEnd)
                            .transition(.opacity)
                    }
                }
                // Its own frame like a countdown's; the deploy's dots are its right end (spec CL-33).
                .background {
                    let inset = index == 0 ? 1 : 1 + AIPillFrame.ringGap
                    AIPillOutline(radius: diameter / 2, rightCap: !dots, inset: inset)
                        .stroke(AIPillFrame.color, lineWidth: AIPillFrame.lineWidth)
                    if index > 0 {
                        // Dotted like the usage's to the first session (spec CL-53); the gap is in the inset.
                        AIPillBridge(radius: diameter / 2, gap: 0, inset: inset).fill(AIPillFrame.dotColor)
                    } else if let usageGap {
                        AIPillBridge(radius: diameter / 2, gap: usageGap, dotted: usageGap > 0)
                            .fill(usageGap > 0 ? AIPillFrame.dotColor : AIPillFrame.color)
                    }
                }
            }
            if hidden > 0 {
                OverflowChip(count: hidden, symbol: "chevron.right", help: "\(hidden) more session\(hidden == 1 ? "" : "s")")
                    .padding(.leading, IndicatorLayout.sessionChipGap)
                    .frame(height: diameter)
            }
        }
        .fixedSize()
        .help(text)
        .onChange(of: unfolded) { _, hovered in
            if hovered, let deploy = rings.compactMap(\.deploy).first(where: { $0.phase(now: now) == .failed }) {
                seenFailure = deploy.started
            }
        }
    }

    /// The unfolded text's size, and the room after it so the frame's round end stays clear of it (spec CL-33).
    static let textSize: CGFloat = 11
    static let textEnd: CGFloat = 8

    /// The state's icon or the deploy's count; the deploy's dots on the frame's right half circle (spec CL-32).
    @ViewBuilder private func part(_ ring: Ring, slot: CGFloat, dots: Bool) -> some View {
        ZStack {
            if dots, let deploy = ring.deploy {
                DeployDots(deploy: deploy, diameter: diameter + AIPillFrame.lineWidth, seen: seenFailure == deploy.started)
                    .offset(x: slot / 2 - diameter / 2 - AIPillFrame.lineWidth / 2)
            }
            label(ring).foregroundStyle(tint(ring))
        }
    }

    /// The running deploy's step count, else the state's icon; Working's three dots are drawn,
    /// as the `ellipsis` glyph sits off centre.
    @ViewBuilder private func label(_ ring: Ring) -> some View {
        let symbol = symbol(ring)
        if let deploy = ring.deploy, let steps = Self.steps(deploy, now: now) {
            Text(steps)
                .font(.notch(size: 11, weight: .semibold, design: .rounded))
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.7)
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
    /// Round dots cover less than half of a line: twice its grey looks as strong (spec CL-49, CL-51).
    /// Not `level(0.26)`: that lands in the line's own level, as faint as before.
    static let dotColor = Color.white.opacity(min(AppleStyle.level(0.14) * 2.2, 1))
    /// Between two sessions' frames, more than the two points the frames' own insets leave (spec CL-52).
    static let ringGap: CGFloat = 2

    /// The radius the deploy's dots run on, for a circle of the given size: the frame's line (spec CL-31).
    static func ringRadius(inner: CGFloat) -> CGFloat { inner / 2 - lineWidth / 2 }
}

/// The top and bottom line from the capsule before to this one, across the gap between them (spec CL-34):
/// both capsules stand a point inside their places, `gap` apart; with a gap the line is dotted (CL-46). Filled, not stroked: the lines stop
/// where the capsules' round ends begin, so the see-through grey never lies twice (spec CL-34).
struct AIPillBridge: Shape {
    let radius: CGFloat
    let gap: CGFloat
    /// How far inside its place this capsule's frame starts.
    var inset: CGFloat = 1
    var dotted = true

    func path(in rect: CGRect) -> Path {
        let end = rect.minX + inset + radius, start = rect.minX - 1 - radius - gap
        if dotted { return dots(from: start, to: end, in: rect) }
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

    /// Between the usage and the sessions: grey dots like the deploy's, evenly spaced, clear of
    /// the capsules' round ends (spec CL-46).
    private func dots(from start: CGFloat, to end: CGFloat, in rect: CGRect) -> Path {
        let size = AIPillFrame.lineWidth, step: CGFloat = size + 1.5
        // Where the line clears the round end's stroke: sqrt((r + 1)² - r²), plus the dot's half.
        let inset = (2 * radius + 1).squareRoot() + size / 2 + 0.5
        let from = start + inset, length = end - inset - from
        guard length >= 0 else { return Path() }
        let count = Int(length / step) + 1
        let spacing = count > 1 ? length / CGFloat(count - 1) : 0
        var path = Path()
        for index in 0..<count {
            // On whole points, so a 1× display draws them sharp, not smeared faint (spec CL-49).
            let x = (count > 1 ? from + CGFloat(index) * spacing : from + length / 2).rounded()
            for y in [rect.midY - radius, rect.midY + radius] {
                path.addEllipse(in: CGRect(x: x - size / 2, y: y - size / 2, width: size, height: size))
            }
        }
        return path
    }
}

extension AIPillBridge {
    /// Between two AIs' usage capsules, which touch.
    static var betweenUsages: some View {
        AIPillBridge(radius: IndicatorLayout.capsuleHeight / 2, gap: 0, dotted: false).fill(AIPillFrame.color)
    }
}

/// A session's frame (spec CL-33): a capsule a point inside its place, like the usage's beside it;
/// without its right half while a deploy's dots stand there (CL-32).
struct AIPillOutline: Shape {
    let radius: CGFloat
    var rightCap = true
    /// Left of a session after another, further in: a gap between the frames (spec CL-52).
    var inset: CGFloat = 1

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let start = rect.minX + inset + radius, end = max(rect.maxX - 1 - radius, start)
        let top = rect.midY - radius, bottom = rect.midY + radius
        path.move(to: CGPoint(x: start, y: top))
        path.addLine(to: CGPoint(x: end, y: top))
        if rightCap {
            path.addArc(
                center: CGPoint(x: end, y: rect.midY), radius: radius, startAngle: .degrees(-90), endAngle: .degrees(90), clockwise: false
            )
        } else {
            path.move(to: CGPoint(x: end, y: bottom))
        }
        path.addLine(to: CGPoint(x: start, y: bottom))
        path.addArc(
            center: CGPoint(x: start, y: rect.midY), radius: radius, startAngle: .degrees(90), endAngle: .degrees(270), clockwise: false
        )
        return path
    }
}
