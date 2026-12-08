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

/// A deploy's steps as short pills on the right half of the session's circle, from the top down
/// (spec CL-31): done green, running blue and pulsing, waiting grey, failed red. They are the AI
/// pill's right end; with many steps the arc reaches past the half, and only then do they shrink.
/// Once deployed all green for two seconds, then they fade into a grey end; a failure's red stays a
/// minute or until the session is hovered.
struct DeployDots: View {
    let deploy: DeployProgress
    /// The circle the dots sit on.
    let diameter: CGFloat
    /// Hovered: a failure's dots are taken away.
    var seen = false
    /// A grey half circle in their place while they are hidden: the pill's end (spec CL-31).
    var cap = true

    @State private var pulse = false

    static let greenFor: TimeInterval = 2
    static let failedFor: TimeInterval = 60
    /// The clear space between two steps, in points.
    static let gap: CGFloat = 1.5

    /// One step's mark: its middle and length as angles (0 is right, clockwise), and its thickness.
    struct Mark: Equatable {
        var middle: Double
        var length: Double
        var thickness: CGFloat
    }

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            let phase = deploy.phase(now: context.date)
            let states = deploy.lines(now: context.date).filter { !$0.isRun }.map(\.state)
            let shown = Self.isShown(deploy, now: context.date, seen: seen)
            ZStack {
                if cap {
                    HalfRing(right: true)
                        .stroke(AIPillFrame.color, lineWidth: AIPillFrame.lineWidth)
                        .frame(width: 2 * radius, height: 2 * radius)
                        .opacity(shown ? 0 : 1)
                }
                dots(states, phase: phase).opacity(shown ? 1 : 0)
            }
            .animation(.easeOut(duration: 0.8), value: shown)
        }
        .frame(width: diameter, height: diameter)
        .onAppear {
            withAnimation(.easeInOut(duration: 0.8).repeatForever(autoreverses: true)) { pulse = true }
        }
    }

    /// On the pill outline's circle (spec CL-31).
    private var radius: CGFloat { AIPillFrame.ringRadius(inner: diameter) }

    @ViewBuilder private func dots(_ states: [DeployProgress.StepState], phase: DeployProgress.Phase) -> some View {
        let marks = Self.marks(count: states.count, radius: radius, thickness: diameter >= 20 ? 3 : 2)
        ZStack {
            ForEach(Array(zip(states, marks).enumerated()), id: \.offset) { _, pair in
                let (state, mark) = pair
                // The round caps add half a thickness at each end.
                let stroke = max(mark.length - Double(mark.thickness / radius), 0.0001)
                Circle()
                    .trim(from: 0, to: stroke / (2 * .pi))
                    .stroke(Self.color(state, phase: phase), style: StrokeStyle(lineWidth: mark.thickness, lineCap: .round))
                    .frame(width: 2 * radius, height: 2 * radius)
                    .rotationEffect(.radians(mark.middle - stroke / 2))
                    .opacity(state == .running && phase != .stalled && pulse ? 0.35 : 1)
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

    /// The steps from the top down the right half, `gap` apart: a dot each at least, a short pill at
    /// most. When dots no longer fit in the half, the arc grows past it (up to 240°); after that the
    /// marks get thinner, never closer, down to a point thick.
    static func marks(count: Int, radius: CGFloat, thickness: CGFloat) -> [Mark] {
        guard count > 0, radius > 0 else { return [] }
        let gap = Double(Self.gap / radius), dot = Double(thickness / radius)
        // Past 240° only as far as one-point marks need, so the gap always stays.
        let widest = min(max(4 * .pi / 3, Double(count) * (Double(1 / radius) + gap)), 1.8 * .pi)
        let span = min(max(Double(count) * (dot + gap), .pi), widest)
        let pitch = span / Double(count)
        let length = min(pitch - gap, 2.5 * dot)
        let thin = min(thickness, max(CGFloat(length) * radius, 1))
        return (0..<count).map { index in
            Mark(middle: -span / 2 + (Double(index) + 0.5) * pitch, length: max(length, Double(thin / radius)), thickness: thin)
        }
    }

    static func color(_ state: DeployProgress.StepState, phase: DeployProgress.Phase) -> Color {
        if phase == .stalled, state == .running { return Color.white.level(0.45) }
        return DeployStepBar.color(state)
    }
}

/// The right or the left half of a circle, drawn from the top (spec CL-31).
struct HalfRing: Shape {
    var right: Bool

    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.addArc(
            center: CGPoint(x: rect.midX, y: rect.midY), radius: min(rect.width, rect.height) / 2,
            startAngle: .degrees(-90), endAngle: .degrees(90), clockwise: !right
        )
        return path
    }
}
