import SwiftUI

/// A round level indicator with the value in the middle (spec H-3, CL-6): the ring fills
/// clockwise from the top. Sized and stroked to stay crisp on non-Retina displays too.
struct LevelRing: View {
    /// 0…1
    let fraction: Double
    let color: Color
    /// Shown in the middle, e.g. "62".
    let label: String
    /// Smaller in a pill's row, so the ring stays inside the pill (spec D-31).
    var diameter: CGFloat = LevelRing.size
    /// The number's colour, when not the ring's (spec CL-22).
    var labelColor: Color?
    /// A full ring reads heavier than a partial one: the session's ring is drawn a point thinner
    /// so it looks as thick as the usage ring (spec CL-28).
    var thin = false

    /// Even size and a 3-point line: the ring keeps its shape on non-Retina displays, where every
    /// point is a single pixel.
    /// Large enough that "100" stays clear of the ring (spec H-3).
    static let size: CGFloat = 28
    private var lineWidth: CGFloat { diameter >= 24 ? (thin ? 2 : 3) : 2 }
    /// The ring's inside less a margin on each side.
    private var textWidth: CGFloat { diameter - 2 * lineWidth - (diameter >= 24 ? 6 : 2) }
    private var fontScale: CGFloat { max(diameter / Self.size, 0.75) }

    var body: some View {
        ZStack {
            Circle()
                .stroke(Color.white.level(0.22), lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: min(max(fraction, 0), 1))
                .stroke(color, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
            Text(label)
                .font(.notch(size: (label.count > 2 ? 8 : 9.5) * fontScale, weight: .bold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(labelColor ?? color)
                .minimumScaleFactor(0.6)
                .lineLimit(1)
                // A gap inside the ring, so the digits never touch it.
                .frame(width: textWidth)
        }
        .padding(lineWidth / 2)
        .frame(width: diameter, height: diameter)
    }

    static func label(for fraction: Double) -> String {
        "\(Int((min(max(fraction, 0), 1) * 100).rounded()))"
    }
}

/// A deploy's steps as dots on a half circle left of the session's "3/7", from the top down
/// (spec CL-31): done green, running blue and pulsing, waiting grey, failed red; over eight steps
/// arcs instead of dots. Once deployed all green for two seconds, then they fade; a failure's red
/// stays a minute or until the session is hovered.
struct DeployDots: View {
    let deploy: DeployProgress
    /// The circle the dots sit on.
    let diameter: CGFloat
    /// Hovered: a failure's dots are taken away.
    var seen = false

    @State private var pulse = false

    static let maxDots = 8
    static let greenFor: TimeInterval = 2
    static let failedFor: TimeInterval = 60

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            let phase = deploy.phase(now: context.date)
            let states = deploy.lines(now: context.date).filter { !$0.isRun }.map(\.state)
            dots(states, phase: phase)
                .opacity(Self.isShown(deploy, now: context.date, seen: seen) ? 1 : 0)
                .animation(.easeOut(duration: 0.8), value: Self.isShown(deploy, now: context.date, seen: seen))
        }
        .frame(width: diameter, height: diameter)
        .onAppear {
            withAnimation(.easeInOut(duration: 0.8).repeatForever(autoreverses: true)) { pulse = true }
        }
    }

    @ViewBuilder private func dots(_ states: [DeployProgress.StepState], phase: DeployProgress.Phase) -> some View {
        let dot: CGFloat = diameter >= 20 ? 4 : 3
        let radius = diameter / 2 - dot / 2
        ZStack {
            ForEach(Array(states.enumerated()), id: \.offset) { index, state in
                let color = Self.color(state, phase: phase)
                let opacity = state == .running && phase != .stalled && pulse ? 0.35 : 1
                if states.count > Self.maxDots {
                    let span = Self.arc(index: index, count: states.count)
                    Circle().trim(from: span.lowerBound, to: span.upperBound)
                        .stroke(color, style: StrokeStyle(lineWidth: dot - 1, lineCap: .butt))
                        .padding(dot / 2)
                        .opacity(opacity)
                } else {
                    let point = Self.point(index: index, count: states.count, radius: radius)
                    Circle().fill(color).frame(width: dot, height: dot)
                        .sharpPosition(x: diameter / 2 + point.x, y: diameter / 2 + point.y)
                        .opacity(opacity)
                }
            }
        }
    }

    /// Running, or deployed two seconds ago, or failed a minute ago and not yet hovered.
    static func isShown(_ deploy: DeployProgress, now: Date, seen: Bool) -> Bool {
        switch deploy.phase(now: now) {
        case .deploying, .stalled: true
        case .deployed: now.timeIntervalSince(deploy.finished ?? now) < greenFor
        case .failed: !seen && now.timeIntervalSince(deploy.finished ?? deploy.updated) < failedFor
        }
    }

    /// The step's place from the centre: top, then down the left side to the bottom.
    static func point(index: Int, count: Int, radius: CGFloat) -> CGPoint {
        let angle = (270 - 180 * (Double(index) + 0.5) / Double(max(count, 1))) * .pi / 180
        return CGPoint(x: radius * cos(angle), y: radius * sin(angle))
    }

    /// The step's arc as a share of a circle (which starts on the right, clockwise): from the top
    /// (0.75) down the left (0.5) to the bottom (0.25), with a small gap.
    static func arc(index: Int, count: Int) -> ClosedRange<CGFloat> {
        let share = 0.5 / CGFloat(max(count, 1)), gap = min(share / 4, 0.01)
        return (0.75 - CGFloat(index + 1) * share + gap)...(0.75 - CGFloat(index) * share - gap)
    }

    static func color(_ state: DeployProgress.StepState, phase: DeployProgress.Phase) -> Color {
        if phase == .stalled, state == .running { return Color.white.level(0.45) }
        return DeployStepBar.color(state)
    }
}
