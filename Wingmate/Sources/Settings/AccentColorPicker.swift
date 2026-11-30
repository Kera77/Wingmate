import AppKit
import SwiftUI

/// Settings › Appearance › Accent colour: the notch's own accent instead of the macOS one
/// (spec D-17g). A colour field (hue across, saturation down) and the R, G, B sliders under it;
/// Reset to Default goes back to the system's colour.
struct AccentColorPicker: View {
    static let key = "glassAccentHex"
    @AppStorage(Self.key) private var hex = ""
    @State private var isOpen = false
    private let systemAccent = SystemAccent.shared

    var body: some View {
        LabeledContent("Accent colour") {
            HStack(spacing: 8) {
                Circle()
                    .fill(Color(nsColor: current))
                    .overlay(Circle().strokeBorder(.secondary.opacity(0.5), lineWidth: 1))
                    .frame(width: 16, height: 16)
                Text(isCustom ? hex : "System")
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
                Button(isOpen ? "Done" : "Choose…") { withAnimation(Motion.quick) { isOpen.toggle() } }
            }
        }
        if isOpen {
            VStack(alignment: .leading, spacing: 10) {
                ColorField(rgb: rgb) { hex = $0 }
                    .frame(height: 120)
                channel("Red", \.red)
                channel("Green", \.green)
                channel("Blue", \.blue)
                HStack {
                    Spacer()
                    Button("Reset to Default") { hex = "" }
                        .disabled(!isCustom)
                }
            }
            .padding(.vertical, 4)
        } else if isCustom {
            HStack {
                Spacer()
                Button("Reset to Default") { hex = "" }
            }
        }
    }

    /// The own colour, nil when none is set.
    static func color(_ hex: String) -> NSColor? {
        guard let rgb = TintColor.rgb(hex) else { return nil }
        return NSColor(srgbRed: rgb.red, green: rgb.green, blue: rgb.blue, alpha: 1)
    }

    private var isCustom: Bool { TintColor.rgb(hex) != nil }

    private var current: NSColor { Self.color(hex) ?? systemAccent.color }

    /// The shown colour in sRGB: the own one, else the system's as the starting point.
    private var rgb: TintColor.RGB {
        if let own = TintColor.rgb(hex) { return own }
        let color = systemAccent.color.usingColorSpace(.sRGB) ?? .systemBlue
        return TintColor.RGB(red: color.redComponent, green: color.greenComponent, blue: color.blueComponent)
    }

    private func channel(_ title: String, _ key: KeyPath<TintColor.RGB, Double>) -> some View {
        SettingsSlider(title: title, value: Binding(
            get: { (rgb[keyPath: key] * 255).rounded() },
            set: { value in
                var parts = (red: rgb.red, green: rgb.green, blue: rgb.blue)
                let part = value / 255
                switch key {
                case \TintColor.RGB.red: parts.red = part
                case \TintColor.RGB.green: parts.green = part
                default: parts.blue = part
                }
                hex = TintColor.hex(red: parts.red, green: parts.green, blue: parts.blue)
            }
        ), range: 0...255, step: 1) { "\(Int($0))" }
    }
}

/// Hue from left to right, saturation from the top (full) to the bottom (white); a drag or a
/// click picks the colour under the pointer.
private struct ColorField: View {
    let rgb: TintColor.RGB
    let pick: (String) -> Void

    private static let hues: [Color] = stride(from: 0.0, through: 1.0, by: 1.0 / 12).map {
        Color(hue: $0, saturation: 1, brightness: 1)
    }

    var body: some View {
        GeometryReader { proxy in
            let size = proxy.size
            let position = marker(in: size)
            ZStack(alignment: .topLeading) {
                LinearGradient(colors: Self.hues, startPoint: .leading, endPoint: .trailing)
                LinearGradient(colors: [.white.opacity(0), .white], startPoint: .top, endPoint: .bottom)
                Circle()
                    .strokeBorder(.white, lineWidth: 2)
                    .background(Circle().fill(Color(red: rgb.red, green: rgb.green, blue: rgb.blue)))
                    .shadow(color: .black.opacity(0.4), radius: 2)
                    .frame(width: 16, height: 16)
                    .offset(x: position.x - 8, y: position.y - 8)
                    .allowsHitTesting(false)
            }
            .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 6, style: .continuous).strokeBorder(.secondary.opacity(0.4), lineWidth: 1))
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 0).onChanged { value in
                let hue = min(max(value.location.x / max(size.width, 1), 0), 0.999)
                let saturation = 1 - min(max(value.location.y / max(size.height, 1), 0), 1)
                let color = NSColor(hue: hue, saturation: saturation, brightness: 1, alpha: 1).usingColorSpace(.sRGB) ?? .white
                pick(TintColor.hex(red: color.redComponent, green: color.greenComponent, blue: color.blueComponent))
            })
        }
        .accessibilityLabel("Colour field")
    }

    /// Where the colour sits on the field: its hue across, its saturation down.
    private func marker(in size: CGSize) -> CGPoint {
        let color = NSColor(srgbRed: rgb.red, green: rgb.green, blue: rgb.blue, alpha: 1)
        return CGPoint(x: color.hueComponent * size.width, y: (1 - color.saturationComponent) * size.height)
    }
}
