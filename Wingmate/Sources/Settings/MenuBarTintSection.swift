import SwiftUI

/// Settings › Menu bar › Color (spec MB-7, MB-8, MB-11, MB-12, MB-15, MB-17, MB-18).
struct MenuBarTintSection: View {
    @Bindable var tint: MenuBarTintService

    var body: some View {
        Section {
            Picker("Color", selection: $tint.style.kind) {
                ForEach(MenuBarTintStyle.Kind.allCases, id: \.self) { Text($0.rawValue).tag($0) }
            }
            if tint.style.kind != .off {
                preview
                if tint.style.kind == .gradient {
                    Picker("Direction", selection: $tint.style.direction) {
                        ForEach(MenuBarTintStyle.Direction.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                    }
                    presets
                }
                Toggle("Same in Light and Dark", isOn: $tint.style.sameInBoth)
                colorRow(tint.style.sameInBoth ? "Colors" : "Light", pair: $tint.style.light)
                if !tint.style.sameInBoth { colorRow("Dark", pair: $tint.style.dark) }
                if tint.style.kind == .gradient, tint.style.direction == .center {
                    Toggle("Follow the notch", isOn: Binding(
                        get: { tint.style.followsNotch == true }, set: { tint.style.followsNotch = $0 }
                    ))
                    .help("The middle color is as wide as the notch; the outer colors rise right after its edges")
                }
                if tint.style.kind == .gradient, tint.style.direction == .center, !tint.style.isFollowingNotch {
                    LabeledContent("Color stops") {
                        HStack(spacing: 8) {
                            MiddleStopSlider(style: $tint.style).frame(width: 180)
                            Text(MiddleStopSlider.percents(tint.style))
                                .monospacedDigit()
                                .foregroundStyle(.secondary)
                                .frame(width: 92, alignment: .trailing)
                        }
                    }
                }
                SettingsSlider(
                    title: "Opacity", value: $tint.style.opacity,
                    range: MenuBarTintStyle.opacityRange.lowerBound...(tint.liesOver ? MenuBarTintStyle.overMenuBarLimit : 1)
                ) {
                    "\(Int(($0 * 100).rounded())) %"
                }
            }
            // Always listed, so it is found; it works once the menu bar has a color (spec MB-25).
            Toggle("Tint the notch's glass with this color", isOn: Binding(
                get: { tint.style.tintsNotchGlass == true }, set: { tint.style.tintsNotchGlass = $0 }
            ))
            .disabled(tint.style.kind == .off)
            .help("With a glass design the notch takes the menu bar's color instead of the accent color; set a Color first")
        } header: {
            Text("Menu bar color")
        } footer: {
            Text("Tints the whole menu bar on every display; the notch stays black. Hidden in full screen and Mission Control. "
                + (tint.liesOver
                    ? "The tint lies over the menu bar, so it stays see-through (at most 80 %). For a solid color, turn off "
                        + "System Settings › Menu Bar › Show menu bar background."
                    : "The tint lies under the titles and icons, so it can be fully solid. Meanwhile the wallpaper's menu bar "
                        + "strip is black so the titles stay white; turning the color off brings the wallpaper back."))
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        // The menu bar background may have changed in System Settings meanwhile (spec MB-19).
        .onAppear { tint.update() }
    }

    private var preview: some View {
        MenuBarTintView(service: tint)
            .frame(height: 24)
            .overlay(alignment: .leading) {
                HStack(spacing: 14) {
                    Image(systemName: "apple.logo")
                    Text("Finder").bold()
                    Text("File")
                    Text("Edit")
                    Text("View")
                }
                .font(.system(size: 12))
                .padding(.leading, 10)
            }
            .clipShape(RoundedRectangle(cornerRadius: 6))
            .accessibilityLabel("Preview of the menu bar")
    }

    private var presets: some View {
        LabeledContent("Presets") {
            HStack(spacing: 6) {
                ForEach(MenuBarTintStyle.presets, id: \.name) { preset in
                    Button {
                        var pair = preset.pair
                        pair.middle = tint.style.light.middle
                        tint.style.light = pair
                        if tint.style.sameInBoth { tint.style.dark = pair }
                    } label: {
                        LinearGradient(
                            colors: [TintColor.color(preset.pair.start), TintColor.color(preset.pair.end)],
                            startPoint: .leading, endPoint: .trailing
                        )
                        .frame(width: 34, height: 16)
                        .clipShape(RoundedRectangle(cornerRadius: 4))
                    }
                    .buttonStyle(.plain)
                    .help(preset.name)
                    .accessibilityLabel(preset.name)
                }
            }
        }
    }

    private func colorRow(_ title: String, pair: Binding<MenuBarTintStyle.Pair>) -> some View {
        LabeledContent(title) {
            HStack(spacing: 8) {
                TintSwatchPicker(title: tint.style.kind == .gradient ? "Start" : "Color", hex: pair.start)
                if tint.style.kind == .gradient {
                    if tint.style.direction == .center {
                        TintSwatchPicker(title: "Middle", hex: Binding(
                            get: { pair.wrappedValue.middle ?? MenuBarTintStyle.defaultMiddle },
                            set: { pair.wrappedValue.middle = $0 }
                        ))
                    }
                    TintSwatchPicker(title: "End", hex: pair.end)
                }
            }
        }
    }
}
