import SwiftUI

/// The current session in the AI pill, right of the usage number (spec CL-29): its state's icon in
/// its colour, during a deploy its steps ("3/7") while the pill's outline shows them. A Codex
/// deploy gets a small pill of its own after it (CL-27). Hovered, the text unfolds to the right (CS-32).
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
    }

    /// Claude's session sits in the shared pill; a Codex deploy has its own outline (spec CL-29).
    @ViewBuilder private func part(_ ring: Ring) -> some View {
        if ring.state == nil, let deploy = ring.deploy {
            AIPillOutline(fraction: 1, color: tint(ring), deploy: deploy, diameter: diameter)
                .overlay { label(ring).foregroundStyle(tint(ring)) }
        } else {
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

/// The AI pill's outline (spec CL-29): the usage from the top centre clockwise, or a running
/// deploy's steps along it (CL-23); the two fade into each other.
struct AIPillOutline: View {
    let fraction: Double
    let color: Color
    let deploy: DeployProgress?
    var diameter: CGFloat = LevelRing.size

    private var lineWidth: CGFloat { diameter >= 24 ? 3 : 2 }

    var body: some View {
        ZStack {
            if let deploy {
                DeployRingSegments(deploy: deploy, lineWidth: lineWidth, capsule: true)
                    .transition(.opacity)
            } else {
                ZStack {
                    ClockwiseCapsule().stroke(Color.white.level(0.22), lineWidth: lineWidth)
                    ClockwiseCapsule()
                        .trim(from: 0, to: min(max(fraction, 0), 1))
                        .stroke(color, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                }
                .transition(.opacity)
            }
        }
        .padding(lineWidth / 2)
        // Only the switch between usage and deploy fades; the outline itself is not animated.
        .animation(.easeInOut(duration: 0.35), value: deploy != nil)
    }
}
