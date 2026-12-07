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
    /// A deploy's steps in place of the line (spec CL-23).
    var deploy: DeployProgress?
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
            if let deploy {
                DeployRingSegments(deploy: deploy, lineWidth: lineWidth)
            } else {
                Circle()
                    .stroke(Color.white.level(0.22), lineWidth: lineWidth)
                Circle()
                    .trim(from: 0, to: min(max(fraction, 0), 1))
                    .stroke(color, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                    .rotationEffect(.degrees(-90))
            }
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

/// One arc per deploy step around the ring, from the top clockwise, coloured like the drop-down's
/// bar: done green, running blue and pulsing, waiting grey, failed red (spec CL-23). Round the AI
/// pill too, along its outline (spec CL-29).
struct DeployRingSegments: View {
    let deploy: DeployProgress
    let lineWidth: CGFloat
    /// Along a pill's outline instead of a circle (spec CL-29).
    var capsule = false

    @State private var pulse = false

    var body: some View {
        TimelineView(.periodic(from: .now, by: 5)) { context in
            let phase = deploy.phase(now: context.date)
            let states = deploy.lines(now: context.date).filter { !$0.isRun }.map(\.state)
            GeometryReader { proxy in
                let gap = Self.gap(count: states.count, length: Self.length(of: proxy.size, capsule: capsule))
                ZStack {
                    ForEach(Array(states.enumerated()), id: \.offset) { index, state in
                        let share = 1 / Double(max(states.count, 1))
                        let running = state == .running && phase != .stalled
                        let start = Double(index) * share + gap / 2, end = Double(index + 1) * share - gap / 2
                        // The circle's path starts on the right, the pill's at the top centre.
                        (capsule ? AnyShape(ClockwiseCapsule().trim(from: start, to: end))
                            : AnyShape(Circle().trim(from: start, to: end).rotation(.degrees(-90))))
                            .stroke(Self.color(state, phase: phase), style: StrokeStyle(lineWidth: lineWidth, lineCap: .butt))
                            .opacity(running && pulse ? 0.35 : 1)
                    }
                }
            }
        }
        .onAppear {
            withAnimation(.easeInOut(duration: 0.8).repeatForever(autoreverses: true)) { pulse = true }
        }
    }

    /// Two points between the arcs, a share of the outline; none for a single step.
    static func gap(count: Int, length: CGFloat) -> Double {
        guard count > 1, length > 0 else { return 0 }
        return min(2 / Double(length), 0.5 / Double(count))
    }

    /// The outline's length: a circle's, or a pill's (two straight sides and a circle).
    static func length(of size: CGSize, capsule: Bool) -> CGFloat {
        let diameter = min(size.width, size.height)
        return diameter * .pi + (capsule ? 2 * max(size.width - size.height, 0) : 0)
    }

    static func color(_ state: DeployProgress.StepState, phase: DeployProgress.Phase) -> Color {
        if phase == .stalled, state == .running { return Color.white.level(0.45) }
        return DeployStepBar.color(state)
    }
}
