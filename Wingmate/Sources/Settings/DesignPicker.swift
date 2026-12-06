import SwiftUI

/// The Design choice as equal segments that fill the row from edge to edge, however many
/// designs there are (spec D-34). Used in Settings › Appearance and in the tour.
struct DesignPicker: View {
    @Binding var selection: NotchDesign
    @Namespace private var marker

    var body: some View {
        HStack(spacing: 2) {
            ForEach(NotchDesign.wingmate, id: \.self) { design in
                segment(design)
            }
        }
        .padding(2)
        .background(RoundedRectangle(cornerRadius: 7, style: .continuous).fill(Color.primary.opacity(0.07)))
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Design")
    }

    private func segment(_ design: NotchDesign) -> some View {
        let isOn = selection == design
        return Button {
            withAnimation(.snappy(duration: 0.2)) { selection = design }
        } label: {
            Text(design.title)
                .font(.system(size: 11, weight: isOn ? .semibold : .regular))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 4)
                .background {
                    if isOn {
                        RoundedRectangle(cornerRadius: 5, style: .continuous)
                            .fill(Color.primary.opacity(0.16))
                            .matchedGeometryEffect(id: "marker", in: marker)
                    }
                }
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}

/// The style above the designs: Wingmate or Liquid glass (spec LG-1). Used in Settings ›
/// Appearance and in the tour.
struct StylePicker: View {
    @Bindable var settings: AppSettings

    var body: some View {
        Picker("Style", selection: $settings.liquidGlass) {
            Text("Wingmate").tag(false)
            Text("Liquid glass").tag(true)
        }
        .pickerStyle(.segmented)
        .disabled(!Self.isAvailable && !settings.liquidGlass)
    }

    /// The system's Liquid Glass comes with macOS 26 (spec LG-1).
    static var isAvailable: Bool {
        if #available(macOS 26.0, *) { return true }
        return false
    }
}

extension AppSettings {
    /// Clear (0) to tinted (1) glass in the Liquid glass style (spec LG-3).
    nonisolated static let liquidTintKey = "liquidTint"
    /// The Wingmate design to go back to when the Liquid glass style is turned off (spec LG-1).
    nonisolated static let wingmateDesignKey = "wingmateDesign"

    /// The Liquid glass style instead of a Wingmate design; turned off, the last Wingmate design
    /// comes back (spec LG-1).
    var liquidGlass: Bool {
        get { design == .liquid }
        set {
            guard newValue != liquidGlass else { return }
            if newValue {
                defaults.set(design.rawValue, forKey: Self.wingmateDesignKey)
                design = .liquid
            } else {
                design = defaults.string(forKey: Self.wingmateDesignKey).flatMap(NotchDesign.init(rawValue:)) ?? .black
            }
        }
    }
}
