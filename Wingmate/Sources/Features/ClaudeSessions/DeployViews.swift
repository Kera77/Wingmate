import SwiftUI

/// The seven steps as a thin bar, then "Deploy 1.20.1 (test) · 5/7 CI and release build · 4 min" (spec CS-18).
struct DeploySummaryLine: View {
    let deploy: DeployProgress

    var body: some View {
        TimelineView(.periodic(from: .now, by: 5)) { context in
            HStack(spacing: 6) {
                DeployStepBar(deploy: deploy, now: context.date)
                    .frame(width: 56, height: 4)
                Text(deploy.summary(now: context.date))
                    .font(.notch(size: 11))
                    .foregroundStyle(deploy.phase(now: context.date) == .failed ? Color.red : Color.white.level(0.55))
                    .lineLimit(1)
                    .truncationMode(.tail)
            }
        }
    }
}

struct DeployStepBar: View {
    let deploy: DeployProgress
    let now: Date

    @State private var pulse = false

    var body: some View {
        let lines = deploy.lines(now: now).filter { !$0.isRun }
        HStack(spacing: 2) {
            ForEach(lines) { line in
                Capsule()
                    .fill(Self.color(line.state))
                    .opacity(line.state == .running && pulse ? 0.45 : 1)
            }
        }
        .onAppear {
            withAnimation(.easeInOut(duration: 0.8).repeatForever(autoreverses: true)) { pulse = true }
        }
    }

    static func color(_ state: DeployProgress.StepState) -> Color {
        switch state {
        case .done: .green
        case .running: Theme.blue
        case .failed: .red
        case .waiting: Color.white.level(0.2)
        }
    }
}

/// Every step with its mark and time, the CI runs under step 5 (spec CS-19, CS-20).
struct DeployStepList: View {
    let deploy: DeployProgress

    static let lineHeight: CGFloat = 16

    var body: some View {
        TimelineView(.periodic(from: .now, by: 5)) { context in
            VStack(alignment: .leading, spacing: 0) {
                ForEach(deploy.lines(now: context.date)) { line in
                    HStack(spacing: 5) {
                        mark(line.state)
                            .frame(width: 12)
                        Text(line.text)
                            .font(.notch(size: 11))
                            .foregroundStyle(line.state == .waiting ? Color.white.level(0.4) : Color.white.level(0.75))
                            .lineLimit(1)
                            .truncationMode(.tail)
                    }
                    .padding(.leading, line.isRun ? 16 : 0)
                    .frame(height: Self.lineHeight, alignment: .leading)
                }
            }
        }
    }

    @ViewBuilder private func mark(_ state: DeployProgress.StepState) -> some View {
        switch state {
        case .done:
            Image(systemName: "checkmark").font(.notch(size: 9, weight: .bold)).foregroundStyle(.green)
        case .running:
            Image(systemName: "ellipsis").font(.notch(size: 9, weight: .bold)).foregroundStyle(Theme.blue)
                .symbolEffect(.variableColor.iterative, options: .repeating)
        case .failed:
            Image(systemName: "xmark").font(.notch(size: 9, weight: .bold)).foregroundStyle(.red)
        case .waiting:
            Circle().fill(Color.white.level(0.25)).frame(width: 4, height: 4)
        }
    }
}

extension DeployProgress.Phase {
    var color: Color {
        switch self {
        case .deploying: Theme.blue
        case .deployed: .green
        case .failed: .red
        case .stalled: Color.white.level(0.6)
        }
    }
}
