import SwiftUI

/// The current session beside the usage ring, on a ring as large as it (spec CL-25): its state's
/// icon in the middle, a deploy's steps around it; a Codex deploy gets a ring of its own after it
/// (CL-27). Hovered, the full text unfolds to the right (spec CS-32).
struct SessionGlanceCapsule: View {
    /// One ring: a Claude Code session's state, or only a deploy (Codex's).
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
                ringView(ring)
                    .frame(width: index == 0 ? IndicatorLayout.ringSlotWidth : IndicatorLayout.extraRingWidth, height: diameter)
            }
            if unfolded, let first = rings.first {
                Text(text)
                    .font(.notch(size: 10, weight: .semibold))
                    .foregroundStyle(tint(first))
                    .lineLimit(1)
                    .padding(.leading, 2)
                    .transition(.opacity)
            }
        }
        .fixedSize()
        .help(text)
    }

    private func ringView(_ ring: Ring) -> some View {
        LevelRing(fraction: 1, color: tint(ring), label: "", diameter: diameter, deploy: ring.deploy, thin: true)
            .overlay { icon(ring).foregroundStyle(tint(ring)) }
    }

    /// Working's three dots are drawn: the `ellipsis` glyph sits off the ring's centre.
    @ViewBuilder private func icon(_ ring: Ring) -> some View {
        let symbol = symbol(ring)
        if symbol == "ellipsis" {
            let dot = (diameter >= 24 ? 3 : 2) as CGFloat
            HStack(spacing: dot / 1.5) { ForEach(0..<3, id: \.self) { _ in Circle().frame(width: dot, height: dot) } }
        } else {
            Image(systemName: symbol).font(.notch(size: 10 * diameter / LevelRing.size, weight: .bold))
        }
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
