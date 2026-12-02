import SwiftUI

/// The busiest processes with the module's Memory / CPU choice, and the ✕ that turns into Quit
/// (spec HT-85, SY-6).
struct TopProcessesTileContent: View {
    @Bindable var stats: StatsService
    @State private var confirming: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 4) {
                Text("Top").font(.notch(size: 10, weight: .medium)).foregroundStyle(.secondary)
                Spacer(minLength: 2)
                sortButton("Mem", byMemory: true)
                sortButton("CPU", byMemory: false)
            }
            if stats.processes.isEmpty {
                Text("Reading…").font(.notch(size: 10)).foregroundStyle(.secondary)
            }
            ScrollView(.vertical) {
                VStack(alignment: .leading, spacing: 3) {
                    ForEach(stats.processes) { process in
                        StatsProcessRow(process: process, byMemory: stats.sortsByMemory, isConfirming: confirming == process.id) {
                            if confirming == process.id {
                                withAnimation(.smooth(duration: 0.3)) { stats.quit(process) }
                                confirming = nil
                            } else {
                                confirming = process.id
                            }
                        }
                        .transition(.opacity)
                    }
                }
                .scrollHandoff()
            }
            .scrollIndicators(.never)
            .scrollBounceBehavior(.basedOnSize)
        }
        .frame(maxHeight: .infinity, alignment: .top)
    }

    private func sortButton(_ title: String, byMemory: Bool) -> some View {
        let isOn = stats.sortsByMemory == byMemory
        return Button { stats.sortsByMemory = byMemory } label: {
            Text(title)
                .font(.notch(size: 9, weight: .semibold))
                .foregroundStyle(isOn ? .white : Color.white.level(0.55))
                .padding(.horizontal, 6)
                .frame(height: 16)
                .background(Capsule().fill(isOn ? Theme.selectedFill : .clear))
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}
