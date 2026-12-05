import SwiftUI

/// The current session beside the usage ring: an icon only, the full text unfolding to the
/// right while hovered (spec CS-31, CS-32). Nothing animates by itself, so the menu bar is not
/// redrawn while a session works.
struct SessionGlanceCapsule: View {
    let state: ClaudeSession.State
    var deploy: DeployProgress.Phase?
    /// Share of the deploy's steps done, 0…1 (spec CS-31).
    var progress: Double = 0
    let text: String
    let unfolded: Bool

    /// The mark's frame; the width code in `IndicatorLayout` counts with it.
    static let markSize: CGFloat = 13

    var body: some View {
        HStack(spacing: 3) {
            mark.frame(width: Self.markSize, height: Self.markSize)
            if unfolded {
                Text(text).font(.notch(size: 10, weight: .semibold)).lineLimit(1).transition(.opacity)
            }
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 2)
        .foregroundStyle(tint)
        .background(Capsule().fill(tint.opacity(0.18)))
        .fixedSize()
        .help(text)
    }

    private var tint: Color { deploy?.color ?? ClaudeSessionStateCapsule.color(state) }

    @ViewBuilder private var mark: some View {
        if deploy == .deploying {
            ZStack {
                Circle().stroke(tint.opacity(0.3), lineWidth: 1.5)
                Circle().trim(from: 0, to: progress).stroke(tint, style: StrokeStyle(lineWidth: 1.5, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                Image(systemName: "shippingbox.fill").font(.notch(size: 6, weight: .bold))
            }
        } else {
            Image(systemName: symbol).font(.notch(size: 9, weight: .bold))
        }
    }

    private var symbol: String {
        switch deploy {
        case .deployed: return "checkmark.seal.fill"
        case .failed: return "xmark.octagon.fill"
        case .stalled: return "hourglass"
        case .deploying, nil: break
        }
        switch state {
        case .working: return "ellipsis"
        case .asks: return "questionmark"
        case .needsYou: return "hand.raised.fill"
        case .ready, .finished: return "checkmark"
        case .background: return "moon.zzz.fill"
        }
    }
}
