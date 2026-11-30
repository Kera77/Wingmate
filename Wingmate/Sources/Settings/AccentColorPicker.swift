import AppKit
import SwiftUI

/// Settings › Appearance › Accent colour: the notch's own accent instead of the macOS one
/// (spec D-17g). A colour field (hue across, saturation down) and a Hex field under it
/// (spec D-17h); Reset to Default goes back to the system's colour. A light colour is dimmed in
/// the glass so white text stays readable (spec D-17i).
struct AccentColorPicker: View {
    static let key = "glassAccentHex"
    @AppStorage(Self.key) private var hex = ""
    @State private var isOpen = false
    /// What is typed in the Hex field; taken when it is a whole colour.
    @State private var typed = ""
    @FocusState private var typing: Bool
    private let systemAccent = SystemAccent.shared

    var body: some View {
        LabeledContent("Accent colour") {
            HStack(spacing: 8) {
                // A fixed width, so the dot does not move as the text changes (spec D-17h).
                Text(isCustom ? hex : "System")
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
                    .frame(width: 70, alignment: .trailing)
                dot
                Button(isOpen ? "Done" : "Choose…") { withAnimation(Motion.quick) { isOpen.toggle() } }
            }
        }
        if isOpen {
            VStack(alignment: .leading, spacing: 10) {
                ColorField(rgb: rgb) { hex = $0 }
                    .frame(height: 120)
                HStack(spacing: 8) {
                    Text("Hex")
                    TextField("#RRGGBB", text: $typed)
                        .textFieldStyle(.roundedBorder)
                        .font(.body.monospaced())
                        .frame(width: 96)
                        .focused($typing)
                        .onSubmit(take)
                        .onChange(of: typed) { _, _ in if Self.parse(typed) != nil { take() } }
                    dot
                    Spacer()
                    Button("Reset to Default") { hex = "" }
                        .disabled(!isCustom)
                }
                if isDimmed {
                    Text("A light colour is dimmed in the glass, so white text stays readable.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .padding(.vertical, 4)
            .onAppear { typed = shownHex }
            .onChange(of: hex) { _, _ in if !typing || Self.parse(typed) != hex { typed = shownHex } }
            .onChange(of: typing) { _, now in if !now { typed = shownHex } }
        } else if isCustom {
            HStack {
                Spacer()
                Button("Reset to Default") { hex = "" }
            }
        }
    }

    private var dot: some View {
        Circle()
            .fill(Color(nsColor: current))
            .overlay(Circle().strokeBorder(.secondary.opacity(0.5), lineWidth: 1))
            .frame(width: 16, height: 16)
    }

    /// Takes the typed colour; "#1E90FF", "1e90ff" and "#19F" all work (spec D-17h).
    private func take() {
        guard let parsed = Self.parse(typed) else { typed = shownHex; return }
        if parsed != hex { hex = parsed }
    }

    /// "#RRGGBB" from what is typed: six hex digits, or three doubled; nil otherwise.
    nonisolated static func parse(_ text: String) -> String? {
        var digits = text.trimmingCharacters(in: .whitespaces).uppercased()
        if digits.hasPrefix("#") { digits.removeFirst() }
        guard digits.allSatisfy(\.isHexDigit) else { return nil }
        if digits.count == 3 { digits = digits.map { "\($0)\($0)" }.joined() }
        return digits.count == 6 ? "#" + digits : nil
    }

    /// The own colour, nil when none is set.
    static func color(_ hex: String) -> NSColor? {
        guard let rgb = TintColor.rgb(hex) else { return nil }
        return NSColor(srgbRed: rgb.red, green: rgb.green, blue: rgb.blue, alpha: 1)
    }

    private var isCustom: Bool { TintColor.rgb(hex) != nil }

    private var current: NSColor { Self.color(hex) ?? systemAccent.color }

    private var isDimmed: Bool { AccentContrast.luminance(current) > AccentContrast.maxLuminance }

    /// The shown colour in sRGB: the own one, else the system's as the starting point.
    private var rgb: TintColor.RGB {
        if let own = TintColor.rgb(hex) { return own }
        let color = systemAccent.color.usingColorSpace(.sRGB) ?? .systemBlue
        return TintColor.RGB(red: color.redComponent, green: color.greenComponent, blue: color.blueComponent)
    }

    /// The Hex field shows the colour in use, the system's too.
    private var shownHex: String { TintColor.hex(red: rgb.red, green: rgb.green, blue: rgb.blue) }
}

/// Keeps white text readable on the accent-tinted glass (spec D-17i): a colour lighter than a
/// limit is darkened, hue and saturation kept, until it is no lighter than the limit.
enum AccentContrast {
    /// Relative luminance (WCAG) at most this much in the glass: about the macOS blue's.
    static let maxLuminance = 0.24

    static func readable(_ color: NSColor) -> NSColor {
        guard let rgb = color.usingColorSpace(.sRGB) else { return color }
        let light = luminance(rgb)
        guard light > maxLuminance else { return color }
        // Luminance is linear in the linear-light channels: scale them, then back to sRGB.
        let scale = maxLuminance / light
        let channel = { (value: CGFloat) in gamma(linear(value) * scale) }
        return NSColor(srgbRed: channel(rgb.redComponent), green: channel(rgb.greenComponent), blue: channel(rgb.blueComponent), alpha: 1)
    }

    static func luminance(_ color: NSColor) -> Double {
        guard let rgb = color.usingColorSpace(.sRGB) else { return 0 }
        return 0.2126 * linear(rgb.redComponent) + 0.7152 * linear(rgb.greenComponent) + 0.0722 * linear(rgb.blueComponent)
    }

    private static func linear(_ value: CGFloat) -> Double {
        let value = Double(value)
        return value <= 0.04045 ? value / 12.92 : pow((value + 0.055) / 1.055, 2.4)
    }

    private static func gamma(_ value: Double) -> CGFloat {
        CGFloat(value <= 0.0031308 ? value * 12.92 : 1.055 * pow(value, 1 / 2.4) - 0.055)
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
