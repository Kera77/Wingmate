import SwiftUI

/// The editor in the large notch (spec SH-7…SH-10): the tools on top, the shot below.
struct ScreenshotEditorView: View {
    @Bindable var editor: ScreenshotEditor
    var settings: ScreenshotSettings
    let notchHeight: CGFloat
    /// In a window of its own: the toolbar is the window's title bar, the shot below (spec SH-28).
    var isWindow = false
    /// Closes the editor (Close, Esc, ⌘W); in a window it asks about unsaved changes (spec SH-24).
    let close: () -> Void
    /// Closes after a save; nil: the same as `close`.
    var done: (() -> Void)?

    var body: some View {
        layout
        .overlay(alignment: .bottom) {
            if let message = editor.message {
                Text(message)
                    .font(.notch(size: 12, weight: .semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 12)
                    .frame(height: 26)
                    .background(Capsule().fill(Color.black.opacity(0.75)))
                    .padding(.bottom, 22)
                    .transition(.opacity)
            }
        }
        .animation(Motion.quick, value: editor.message)
        .background {
            // ⌘W closes like Close (spec SH-24).
            Button("Close Window", action: close)
                .keyboardShortcut("w", modifiers: .command)
                .opacity(0)
                .frame(width: 0, height: 0)
                .accessibilityHidden(true)
        }
    }
}

extension ScreenshotEditorView {
    @ViewBuilder
    private var layout: some View {
        if isWindow {
            // Like the system's screenshot window: the tools in the title bar, which moves the
            // window, a hairline, then the shot (spec SH-28).
            VStack(spacing: 0) {
                EditorToolbar(editor: editor, tools: settings.tools, close: close, done: done ?? close)
                    .padding(.horizontal, 12)
                    .frame(maxWidth: .infinity)
                    .frame(height: 44)
                    .background(WindowDragArea())
                    .background(Color(white: 0.17))
                Rectangle().fill(Color.black.opacity(0.6)).frame(height: 1)
                EditorCanvas(editor: editor)
                    .padding(14)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        } else {
            VStack(spacing: 8) {
                Color.clear.frame(height: max(notchHeight - 6, 0))
                EditorToolbar(editor: editor, tools: settings.tools, close: close, done: done ?? close)
                EditorCanvas(editor: editor)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .padding(.horizontal, 14)
            .padding(.bottom, 12)
        }
    }
}

/// The editor's room in the notch (spec SH-35), kept in step with `layout` and `EditorToolbar`.
enum EditorToolbarMetrics {
    static let sideMargin: CGFloat = 14
    static let bottomMargin: CGFloat = 12
    /// The gap above the toolbar, the toolbar (30) and the gap under it.
    static let toolbarBlock: CGFloat = 8 + 30 + 8
    /// A tiny shot still leaves room to draw around.
    static let minShotHeight: CGFloat = 120

    /// The toolbar's width: 28 pt buttons with 4 pt gaps, the dividers, the colour, the width
    /// picker, undo and redo, Close and Done, and a little air.
    static func width(tools: [EditorTool]) -> CGFloat {
        let actions = tools.filter(\.isAction).count
        let drawing = tools.count - actions
        let dividers = (actions > 0 ? 1 : 0) + 2
        let items = tools.count + dividers + 1 + 1 + 1 + 2 + 2 // colour, width, spacer, undo/redo, Close/Done
        let fixed: CGFloat = 28 + 84 + 8 + 56 + 46 + 52 // colour, width picker, spacer, undo+redo, Close, Done
        return CGFloat(actions + drawing) * 28 + CGFloat(dividers) * 9 + fixed + CGFloat(items - 1) * 4 + 16
    }
}

/// An empty part of the editor window's title bar: dragging it moves the window (spec SH-28).
private struct WindowDragArea: NSViewRepresentable {
    final class DragView: NSView {
        override var mouseDownCanMoveWindow: Bool { true }

        override func mouseDown(with event: NSEvent) {
            if event.clickCount == 2 {
                window?.performZoom(nil)
            } else {
                window?.performDrag(with: event)
            }
        }
    }

    func makeNSView(context: Context) -> DragView { DragView() }
    func updateNSView(_ nsView: DragView, context: Context) {}
}

private struct EditorToolbar: View {
    @Bindable var editor: ScreenshotEditor
    let tools: [EditorTool]
    let close: () -> Void
    let done: () -> Void

    var body: some View {
        HStack(spacing: 4) {
            ForEach(tools.filter(\.isAction)) { tool in
                button(tool.symbol, help: actionHelp(tool), isOn: tool == .redact && editor.isRedacting) {
                    switch tool {
                    case .copy: editor.copy()
                    case .redact: Task { await editor.redact() }
                    default: if editor.save() { done() }
                    }
                }
            }
            if tools.contains(where: \.isAction) { divider }
            ForEach(tools.filter { !$0.isAction }) { tool in
                button(tool.symbol, help: tool.title, isOn: editor.tool == tool) {
                    editor.commitText()
                    editor.tool = tool
                }
            }
            divider
            colorMenu
            Picker("Width", selection: $editor.widthLevel) {
                ForEach(0..<3, id: \.self) { level in
                    Image(systemName: "circle.fill").font(.notch(size: [5, 8, 11][level])).tag(level)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .fixedSize()
            .help("Line width")
            Spacer(minLength: 8)
            button("arrow.uturn.backward", help: "Undo (⌘Z)", isOn: false, action: editor.undo)
                .keyboardShortcut("z", modifiers: .command)
                .disabled(!editor.canUndo)
            button("arrow.uturn.forward", help: "Redo (⇧⌘Z)", isOn: false, action: editor.redo)
                .keyboardShortcut("z", modifiers: [.command, .shift])
                .disabled(!editor.canRedo)
            divider
            Button("Close", action: close)
                .buttonStyle(.notch)
                .font(.notch(size: 12))
                .foregroundStyle(Color.white.level(0.7))
                .keyboardShortcut(.cancelAction)
                .help("Close without saving (Esc)")
            Button("Done") { if !editor.hasChanges || editor.save() { done() } }
                .buttonStyle(.notch)
                .font(.notch(size: 12, weight: .semibold))
                .foregroundStyle(Theme.blue)
                .keyboardShortcut("s", modifiers: .command)
                .help("Save the changes into the file and close (⌘S)")
                .padding(.leading, 6)
        }
        .frame(height: 30)
    }

    private func actionHelp(_ tool: EditorTool) -> String {
        tool == .redact ? "Redact: blur e-mails, phone and card numbers, IBANs, IP addresses and tokens" : tool.title
    }

    private var divider: some View {
        Rectangle().fill(Color.white.level(0.15)).frame(width: 1, height: 16).padding(.horizontal, 4)
    }

    /// The eight colours, the recent custom ones and the system colour panel (spec SH-17); the
    /// button is a filled circle in the chosen colour (spec SH-30).
    private var colorMenu: some View {
        Button {
            ColorMenu.shared.show(selected: editor.color) { editor.color = $0 } more: {
                ColorPanelBridge.shared.open(color: editor.color) { editor.color = $0 }
            }
        } label: {
            ColorWell(color: Color(nsColor: editor.color))
                .frame(width: 28, height: 26)
                .contentShape(Rectangle())
        }
        .buttonStyle(.notch)
        .notchHover(.circle)
        .help("Colour")
        .accessibilityLabel("Colour")
    }

    private func button(_ symbol: String, help: String, isOn: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.notch(size: 13, weight: .medium))
                .foregroundStyle(isOn ? Color.black : Color.white.level(0.85))
                .frame(width: 28, height: 26)
                .background(RoundedRectangle(cornerRadius: AppleStyle.corner(7), style: .continuous)
                    .fill(isOn ? Color.white : Color.white.level(0.0001)))
                .contentShape(Rectangle())
        }
        .buttonStyle(.notch)
        .notchHover(.rounded(AppleStyle.corner(7)))
        .help(help)
        .accessibilityLabel(help)
    }
}

/// The shot, fitted into the room, with the annotations on it; drags draw with the tool.
private struct EditorCanvas: View {
    @Bindable var editor: ScreenshotEditor
    @State private var dragStart: CGPoint?
    @FocusState private var typing: Bool
    @Environment(\.displayScale) private var displayScale

    var body: some View {
        GeometryReader { proxy in
            let visible = editor.visibleRect
            // Never larger than one image pixel per screen pixel, so a small shot is not blown up
            // and blurred (spec SH-3c).
            let scale = min(proxy.size.width / visible.width, proxy.size.height / visible.height, 1 / max(displayScale, 1))
            let size = CGSize(width: snap(visible.width * scale), height: snap(visible.height * scale))
            // On whole screen pixels: half a pixel off blurs every line on a non-Retina display.
            let origin = CGPoint(x: snap((proxy.size.width - size.width) / 2), y: snap((proxy.size.height - size.height) / 2))
            ZStack(alignment: .topLeading) {
                canvas(visible: visible, scale: scale)
                    .frame(width: size.width, height: size.height)
                    .gesture(drawing(visible: visible, scale: scale))
                if let anchor = editor.textAnchor {
                    textField
                        .offset(x: (anchor.x - visible.minX) * scale, y: (anchor.y - visible.minY) * scale)
                }
            }
            .frame(width: size.width, height: size.height, alignment: .topLeading)
            .clipShape(RoundedRectangle(cornerRadius: AppleStyle.corner(6), style: .continuous))
            .shadow(color: .black.opacity(0.4), radius: 10)
            .offset(x: origin.x, y: origin.y)
        }
    }

    private func snap(_ value: CGFloat) -> CGFloat {
        (value * displayScale).rounded() / max(displayScale, 1)
    }

    private func canvas(visible: CGRect, scale: CGFloat) -> some View {
        Canvas { context, _ in
            context.withCGContext { cgContext in
                cgContext.interpolationQuality = .high
                cgContext.scaleBy(x: scale, y: scale)
                cgContext.translateBy(x: -visible.minX, y: -visible.minY)
                var shown = editor.annotations
                if let draft = editor.draft { shown.append(draft) }
                AnnotationRenderer.draw(editor.image, annotations: shown, effects: editor.effects, in: cgContext)
                if let crop = editor.cropDraft {
                    cgContext.setStrokeColor(NSColor.white.cgColor)
                    cgContext.setLineWidth(2 / scale)
                    cgContext.setLineDash(phase: 0, lengths: [6 / scale, 4 / scale])
                    cgContext.stroke(crop)
                }
            }
        }
    }

    private var textField: some View {
        TextField("Text", text: $editor.typedText)
            .textFieldStyle(.plain)
            .font(.notch(size: 15, weight: .semibold))
            .foregroundStyle(Color(nsColor: editor.color))
            .padding(.horizontal, 4)
            .frame(minWidth: 140)
            .fixedSize()
            .background(RoundedRectangle(cornerRadius: AppleStyle.corner(4)).fill(Color.black.opacity(0.45)))
            .focused($typing)
            .onAppear { typing = true }
            .onSubmit { editor.commitText() }
    }

    private func drawing(visible: CGRect, scale: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { value in
                let start = Self.point(value.startLocation, visible: visible, scale: scale)
                if dragStart == nil {
                    dragStart = start
                    if editor.textAnchor != nil { editor.commitText() }
                }
                editor.drag(from: start, to: Self.point(value.location, visible: visible, scale: scale))
            }
            .onEnded { value in
                let start = dragStart ?? Self.point(value.startLocation, visible: visible, scale: scale)
                editor.endDrag(at: Self.point(value.location, visible: visible, scale: scale), start: start)
                dragStart = nil
            }
    }

    /// A point on the view in the image's pixels.
    nonisolated static func point(_ location: CGPoint, visible: CGRect, scale: CGFloat) -> CGPoint {
        CGPoint(x: visible.minX + location.x / max(scale, 0.0001), y: visible.minY + location.y / max(scale, 0.0001))
    }
}

/// The colour button: a plain filled circle in the chosen colour, with a faint rim so black and
/// white show too (spec SH-30).
private struct ColorWell: View {
    let color: Color

    var body: some View {
        Circle()
            .fill(color)
            .overlay(Circle().strokeBorder(Color.white.opacity(0.35), lineWidth: 1))
            .frame(width: 18, height: 18)
    }
}

/// The colour menu under the pointer: each colour with its swatch, the recent custom ones, and
/// More Colours… (spec SH-17, SH-29). An NSMenu, so the notch stays open while it is up.
@MainActor
private final class ColorMenu: NSObject {
    static let shared = ColorMenu()
    private var choose: (NSColor) -> Void = { _ in }
    private var more: () -> Void = {}

    func show(selected: NSColor, choose: @escaping (NSColor) -> Void, more: @escaping () -> Void) {
        self.choose = choose
        self.more = more
        let menu = NSMenu()
        let current = EditorColor.hex(selected)
        for color in EditorColor.allCases {
            menu.addItem(item(color.rawValue.capitalized, color.nsColor, isOn: EditorColor.hex(color.nsColor) == current))
        }
        let recent = RecentEditorColors.all()
        if !recent.isEmpty {
            menu.addItem(.separator())
            for color in recent { menu.addItem(item(EditorColor.hex(color), color, isOn: EditorColor.hex(color) == current)) }
        }
        menu.addItem(.separator())
        let moreItem = NSMenuItem(title: "More Colours…", action: #selector(pickMore), keyEquivalent: "")
        moreItem.target = self
        menu.addItem(moreItem)
        menu.popUp(positioning: nil, at: NSEvent.mouseLocation, in: nil)
    }

    private func item(_ title: String, _ color: NSColor, isOn: Bool) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: #selector(pick(_:)), keyEquivalent: "")
        item.target = self
        item.representedObject = color
        item.image = Self.swatch(color)
        item.state = isOn ? .on : .off
        return item
    }

    @objc private func pick(_ sender: NSMenuItem) {
        if let color = sender.representedObject as? NSColor { choose(color) }
    }

    @objc private func pickMore() { more() }

    /// A filled circle in the colour, with a faint rim so black and white show too.
    private static func swatch(_ color: NSColor) -> NSImage {
        let image = NSImage(size: NSSize(width: 14, height: 14), flipped: false) { rect in
            let circle = NSBezierPath(ovalIn: rect.insetBy(dx: 1, dy: 1))
            color.setFill()
            circle.fill()
            NSColor.white.withAlphaComponent(0.35).setStroke()
            circle.lineWidth = 1
            circle.stroke()
            return true
        }
        image.isTemplate = false
        return image
    }
}
