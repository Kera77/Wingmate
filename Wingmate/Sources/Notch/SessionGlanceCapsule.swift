import SwiftUI

/// The current session in the AI pill, right of the usage ring (spec CL-29, CL-31): its state's icon
/// in its colour, during a deploy its steps ("3/7") with a mark per step on the right half circle, the pill's end.
/// A Codex deploy gets a small pill of its own after it (CL-27). Hovered, the text unfolds to the right (CS-32).
struct SessionGlanceCapsule: View {
    /// One part: a Claude Code session's state, or only a deploy (Codex's).
    struct Ring: Equatable {
        var state: ClaudeSession.State?
        var deploy: DeployProgress?
    }

    let rings: [Ring]
    let text: String
    let unfolded: Bool
    var diameter: CGFloat = LevelRing.size
    let now: Date

    /// The failed deploy whose red dots a hover has taken away (spec CL-31).
    @State private var seenFailure: Date?

    var body: some View {
        HStack(spacing: 0) {
            ForEach(Array(rings.enumerated()), id: \.offset) { index, ring in
                part(ring)
                    .frame(width: index == 0 ? IndicatorLayout.ringSlotWidth : IndicatorLayout.extraRingWidth, height: diameter)
                if index == 0, unfolded {
                    Text(text)
                        .font(.notch(size: 10, weight: .semibold))
                        .foregroundStyle(tint(ring))
                        .lineLimit(1)
                        .padding(.leading, 2)
                        .transition(.opacity)
                }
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

    /// Claude's session sits in the shared pill; a Codex deploy has a frame of its own (spec CL-29).
    @ViewBuilder private func part(_ ring: Ring) -> some View {
        ZStack {
            // A Codex deploy's own pill: a grey left half, the dots its right one (spec CL-31).
            if ring.state == nil, ring.deploy != nil {
                let inner = AIPillFrame.inner(diameter)
                HalfRing(right: false)
                    .stroke(AIPillFrame.color, lineWidth: AIPillFrame.lineWidth)
                    .frame(width: 2 * AIPillFrame.ringRadius(inner: inner), height: 2 * AIPillFrame.ringRadius(inner: inner))
            }
            if let deploy = ring.deploy {
                // Unfolded, the shared outline closes after the text instead.
                DeployDots(
                    deploy: deploy, diameter: AIPillFrame.inner(diameter), seen: seenFailure == deploy.started,
                    cap: ring.state == nil || !unfolded
                )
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
                .font(.notch(size: 10 * scale, weight: .bold, design: .rounded))
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        } else if symbol == "ellipsis" {
            let dot = (diameter >= 24 ? 3 : 2) as CGFloat
            HStack(spacing: dot / 1.5) { ForEach(0..<3, id: \.self) { _ in Circle().frame(width: dot, height: dot) } }
        } else {
            Image(systemName: symbol).font(.notch(size: 11 * scale, weight: .bold))
        }
    }

    private var scale: CGFloat { max(diameter / LevelRing.size, 0.75) }

    /// "3/7" while a deploy runs (spec CL-29).
    static func steps(_ deploy: DeployProgress, now: Date) -> String? {
        guard deploy.phase(now: now) == .deploying, deploy.step > 0, deploy.stepCount > 0 else { return nil }
        return "\(deploy.step)/\(deploy.stepCount)"
    }

    /// Done is green: the tick stays two minutes after the work (spec CL-27).
    private func tint(_ ring: Ring) -> Color {
        if let phase = ring.deploy?.phase(now: now) { return phase.color }
        let state = ring.state ?? .ready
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
        case .ready, .finished: return "checkmark"
        case .background: return "moon.zzz.fill"
        }
    }
}

/// The AI pill's frame (spec CL-29, CL-31): a plain grey outline round the usage ring and the session.
struct AIPillFrame: View {
    static let lineWidth: CGFloat = 2
    static let color = Color.white.level(0.22)

    var body: some View {
        ClockwiseCapsule()
            .stroke(Self.color, lineWidth: Self.lineWidth)
            .padding(Self.lineWidth / 2)
    }

    /// The ring and the dots inside the frame: a point clear of its line, on an even size (spec D-40).
    static func inner(_ diameter: CGFloat) -> CGFloat {
        max(diameter - 2 * (lineWidth + 1), 10)
    }
}

extension AIPillFrame {
    /// The radius the usage ring's line runs on, inside a ring slot of the given inner size: the
    /// shared outline and the deploy dots use it too (spec CL-31).
    static func ringRadius(inner: CGFloat) -> CGFloat { inner / 2 - lineWidth / 2 }
}

/// The shared pill's outline (spec CL-31): grey lines from the usage ring's centre to the session's;
/// the ring is its left end, the deploy's dots its right one. A grey cap closes an end that has neither.
struct AIPillOutline: Shape {
    let start: CGFloat
    let end: CGFloat
    let radius: CGFloat
    var leftCap = false
    var rightCap = true

    func path(in rect: CGRect) -> Path {
        var path = Path()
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
        if leftCap {
            path.addArc(
                center: CGPoint(x: start, y: rect.midY), radius: radius, startAngle: .degrees(90), endAngle: .degrees(270), clockwise: false
            )
        }
        return path
    }
}
