import AppKit
import SwiftUI

/// A thin bar to drag, 0…1. Drawn here rather than a system slider, so it gets no accent colour
/// when the panel takes the click (spec MU-17). `changed` gets each value and whether the drag ended.
struct LevelSlider: View {
    let value: Double
    let label: String
    var fill: Color = Color.white.level(0.85)
    let changed: (Double, _ ended: Bool) -> Void

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule().fill(fill.opacity(0.2))
                Capsule().fill(fill).frame(width: proxy.size.width * min(max(value, 0), 1))
            }
            .frame(height: 4)
            .frame(maxHeight: .infinity)
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 0)
                .onChanged { changed(Self.level(at: $0.location.x, width: proxy.size.width), false) }
                .onEnded { changed(Self.level(at: $0.location.x, width: proxy.size.width), true) })
        }
        .frame(height: 14)
        .accessibilityElement()
        .accessibilityLabel(label)
        .accessibilityValue("\(Int((value * 100).rounded()))%")
        .accessibilityAdjustableAction { direction in
            changed(min(max(value + (direction == .increment ? 0.1 : -0.1), 0), 1), true)
        }
    }

    nonisolated static func level(at x: CGFloat, width: CGFloat) -> Double {
        width > 0 ? min(max(Double(x / width), 0), 1) : 0
    }
}

/// The built-in display's and each external monitor's brightness, one row each: in the Stats'
/// Displays tile and under the iPad menu (spec H-14).
struct DisplayBrightnessRows: View {
    var displays = ExternalDisplays.shared
    /// In an AppKit menu, which may be light: the system's text colours instead of the notch's white.
    var inMenu = false
    @State private var builtIn = BrightnessControl.brightness()

    /// Something to show: the built-in display answers, or a monitor can be set.
    @MainActor static var hasAny: Bool {
        BrightnessControl.brightness() != nil || ExternalDisplays.shared.monitors.contains { $0.control != .none }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            if let builtIn {
                row("Built-in Display", value: builtIn) { level in
                    self.builtIn = level
                    BrightnessControl.setBrightness(level)
                }
            }
            ForEach(displays.monitors.filter { $0.control != .none }) { monitor in
                row(monitor.name, value: monitor.brightness) { displays.setBrightness($0, of: monitor.id) }
            }
        }
        .foregroundStyle(inMenu ? Color.secondary : Color.white.level(0.6))
        .onAppear { builtIn = BrightnessControl.brightness() }
    }

    private func row(_ name: String, value: Double, set: @escaping (Double) -> Void) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(name).font(.notch(size: 11)).lineLimit(1)
            HStack(spacing: 6) {
                Image(systemName: "sun.min.fill").font(.notch(size: 9))
                LevelSlider(value: value, label: "\(name) brightness", fill: inMenu ? .primary : Color.white.level(0.85)) { level, _ in
                    set(level)
                }
                Image(systemName: "sun.max.fill").font(.notch(size: 10))
            }
        }
    }
}
