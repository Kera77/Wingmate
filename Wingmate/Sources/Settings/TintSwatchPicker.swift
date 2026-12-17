import AppKit
import SwiftUI

/// A colour well that always opens (spec MB-12): a swatch button with a popover of ready-made
/// colours and "Custom…", which opens the system colour panel in front of Settings.
struct TintSwatchPicker: View {
    let title: String
    @Binding var hex: String
    @State private var isOpen = false

    static let swatches: [String] = [
        "#FFFFFF", "#D9D9D9", "#8E8E93", "#3A3A3C", "#000000", "#FF3B30",
        "#FF6A3D", "#FF9500", "#FFCC00", "#34C759", "#20BF9F", "#2CB1BC",
        "#1B6CA8", "#007AFF", "#5856D6", "#7F5AF0", "#AF52DE", "#C33764",
        "#FF2D55", "#A2845E", "#134E5E", "#71B280", "#3A1C71", "#232526"
    ]

    var body: some View {
        Button {
            isOpen.toggle()
        } label: {
            RoundedRectangle(cornerRadius: 5)
                .fill(TintColor.color(hex))
                .frame(width: 38, height: 20)
                .overlay(RoundedRectangle(cornerRadius: 5).strokeBorder(.secondary.opacity(0.5), lineWidth: 1))
        }
        .buttonStyle(.plain)
        .help(title)
        .accessibilityLabel("\(title) color")
        .popover(isPresented: $isOpen, arrowEdge: .bottom) { palette }
    }

    private var palette: some View {
        VStack(alignment: .leading, spacing: 10) {
            LazyVGrid(columns: Array(repeating: GridItem(.fixed(24), spacing: 6), count: 6), spacing: 6) {
                ForEach(Self.swatches, id: \.self) { swatch in
                    Button {
                        hex = swatch
                        isOpen = false
                    } label: {
                        RoundedRectangle(cornerRadius: 4)
                            .fill(TintColor.color(swatch))
                            .frame(width: 24, height: 24)
                            .overlay(
                                RoundedRectangle(cornerRadius: 4)
                                    .strokeBorder(swatch == hex.uppercased() ? Color.accentColor : .secondary.opacity(0.4),
                                                  lineWidth: swatch == hex.uppercased() ? 2 : 1)
                            )
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(swatch)
                }
            }
            Button("Custom…") {
                isOpen = false
                ColorPanelBridge.shared.open(hex: hex) { hex = $0 }
            }
        }
        .padding(12)
    }
}

/// Drives the shared NSColorPanel for one colour at a time and brings it in front.
@MainActor
final class ColorPanelBridge: NSObject {
    static let shared = ColorPanelBridge()
    private var onChange: ((String) -> Void)?
    private var onColor: ((NSColor) -> Void)?

    func open(hex: String, onChange: @escaping (String) -> Void) {
        self.onChange = nil
        onColor = nil
        let panel = NSColorPanel.shared
        panel.showsAlpha = false
        panel.hidesOnDeactivate = true
        if let rgb = TintColor.rgb(hex) {
            panel.color = NSColor(srgbRed: rgb.red, green: rgb.green, blue: rgb.blue, alpha: 1)
        }
        self.onChange = onChange
        show(panel)
    }

    /// Any colour with its opacity, for the screenshot editor (spec SH-17).
    func open(color: NSColor, onColor: @escaping (NSColor) -> Void) {
        onChange = nil
        self.onColor = nil
        let panel = NSColorPanel.shared
        panel.showsAlpha = true
        // It stays while another app is clicked, and the editor with it (spec SH-41).
        panel.hidesOnDeactivate = false
        panel.color = color
        self.onColor = onColor
        show(panel)
    }

    /// The colour panel is open for the screenshot editor, which stays open meanwhile (spec SH-41).
    var isOpenForEditor: Bool { onColor != nil && NSColorPanel.shared.isVisible }

    /// The editor closed: its colour panel goes with it.
    func editorClosed() {
        guard isOpenForEditor else { return }
        onColor = nil
        NSColorPanel.shared.orderOut(nil)
    }

    private func show(_ panel: NSColorPanel) {
        watchReturn()
        panel.setTarget(self)
        panel.setAction(#selector(colorChanged(_:)))
        panel.isContinuous = true
        // Over the notch and the menu bar's tint, which stand above floating windows (spec MB-16).
        panel.level = NSWindow.Level(rawValue: NSWindow.Level.mainMenu.rawValue + 4)
        NSApp.activate()
        panel.orderFrontRegardless()
        panel.makeKey()
    }

    /// Return on the panel keeps the colour set and closes it (spec SH-33). A typed hex value is
    /// taken first: the key goes on to the field, the panel closes right after.
    private var returnMonitor: Any?

    private func watchReturn() {
        guard returnMonitor == nil else { return }
        returnMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            let isReturn = [36, 76].contains(event.keyCode)
            let onPanel = MainActor.assumeIsolated {
                let panel = NSColorPanel.shared
                return panel.isVisible && (panel.isKeyWindow || event.window === panel)
            }
            if isReturn, onPanel {
                Task { @MainActor in ColorPanelBridge.shared.returnPressed() }
            }
            return event
        }
    }

    private func returnPressed() {
        let panel = NSColorPanel.shared
        colorChanged(panel)
        panel.orderOut(nil)
    }

    /// AppKit also sets the shared panel, even a closed one, to the colour of any text that gets the
    /// focus or a selection: that is not the owner's choice (spec MB-34).
    nonisolated static func isChosen(panelVisible: Bool, panelInUse: Bool, textFocusedElsewhere: Bool) -> Bool {
        panelVisible && (panelInUse || !textFocusedElsewhere)
    }

    @objc private func colorChanged(_ sender: NSColorPanel) {
        guard Self.isChosen(
            panelVisible: sender.isVisible, panelInUse: sender.isKeyWindow || NSApp.currentEvent?.window === sender,
            textFocusedElsewhere: NSApp.keyWindow?.firstResponder is NSTextView
        ) else { return }
        onColor?(sender.color.usingColorSpace(.sRGB) ?? sender.color)
        guard let rgb = sender.color.usingColorSpace(.sRGB) else { return }
        onChange?(TintColor.hex(red: rgb.redComponent, green: rgb.greenComponent, blue: rgb.blueComponent))
    }
}
