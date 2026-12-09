import AppKit

/// Text, QR Code, Color and Watch from the capture modes (spec SH-43…SH-46, WA-1, WA-2).
extension ScreenshotService {
    func performTool(_ mode: CaptureMode) async {
        if mode == .color { return await pickColor() }
        if mode == .watch, ScreenWatchService.shared.isFull {
            return tell("Stop one to start another", detail: "At most three areas are watched", symbol: "eye")
        }
        guard case let .area(rect, picked) = await SelectionOverlay.run(.area) else { return }
        try? await Task.sleep(for: .milliseconds(120))
        switch mode {
        case .text:
            guard let image = await ScreenCapture.capture(rect, on: picked) else { return }
            await copyText(of: image)
        case .qrCode:
            guard let image = await ScreenCapture.capture(rect, on: picked) else { return }
            await copyCode(of: image)
        case .watch:
            await startWatch(rect)
        default:
            break
        }
    }

    private func copyCode(of image: CGImage) async {
        let codes = await ScreenTools.codes(in: image)
        guard let first = codes.first else { return tell("No code found", detail: "The clipboard did not change", symbol: "qrcode") }
        copy(first)
        DiagnosticsLog.append("screenshots", "code copied (\(codes.count) found)")
        let more = codes.count > 1 ? " +\(codes.count - 1) more" : ""
        var notice = StickyNotice(title: "Code copied" + more, detail: String(first.prefix(80)), date: Date(), symbol: "qrcode",
                                  sourceName: "Screenshots", stays: 8)
        // Opened only on a click (spec SH-45).
        notice.link = ScreenTools.webLink(first)
        if notice.link != nil { notice.detail = "Click to open · " + notice.detail }
        announce(notice)
    }

    private func copyText(of image: CGImage) async {
        let text = await ScreenTools.text(in: image)
        guard !text.isEmpty else { return tell("No text found", detail: "The clipboard did not change", symbol: "text.viewfinder") }
        copy(text)
        DiagnosticsLog.append("screenshots", "text copied: \(ScreenTools.wordCount(text)) words")
        tell("Copied \(ScreenTools.wordCount(text)) words", detail: String(text.prefix(60)), symbol: "text.viewfinder")
    }

    private func pickColor() async {
        let picked: NSColor? = await withCheckedContinuation { done in
            NSColorSampler().show { color in done.resume(returning: color) }
        }
        guard let color = picked?.usingColorSpace(.sRGB) else { return }
        let parts = (Double(color.redComponent), Double(color.greenComponent), Double(color.blueComponent))
        let text = settings.colorFormat.text(red: parts.0, green: parts.1, blue: parts.2)
        copy(text)
        let others = ColorFormat.allCases.filter { $0 != settings.colorFormat && $0 != .swiftUI }
            .map { $0.text(red: parts.0, green: parts.1, blue: parts.2) }
        tell("Copied \(text)", detail: others.joined(separator: " · "), symbol: "eyedropper")
    }

    /// The rule from a menu at the pointer, a text or number typed when needed (spec WA-2).
    private func startWatch(_ rect: CGRect) async {
        guard let rule = Self.askRule() else { return }
        let area: ScreenWatch.Area
        if let window = ScreenCapture.window(at: CGPoint(x: rect.midX, y: rect.midY)), window.frame.contains(rect) {
            area = .window(window.id, CGRect(x: rect.minX - window.frame.minX, y: window.frame.maxY - rect.maxY,
                                             width: rect.width, height: rect.height))
        } else {
            area = .display(rect)
        }
        ScreenWatchService.shared.start(area, rule: rule)
    }

    private static func askRule() -> ScreenWatch.Rule? {
        let menu = NSMenu()
        let chooser = RuleChooser()
        let titles = ["When It Changes", "When It Stops Changing", "When It Shows…", "When the Number Reaches…"]
        for (tag, title) in titles.enumerated() {
            let item = NSMenuItem(title: title, action: #selector(RuleChooser.pick(_:)), keyEquivalent: "")
            item.tag = tag
            item.target = chooser
            menu.addItem(item)
        }
        menu.popUp(positioning: nil, at: NSEvent.mouseLocation, in: nil)
        switch chooser.picked {
        case 0: return .changes
        case 1: return .stopsChanging
        case 2: return ask("Watch for this text", placeholder: "Done").map { .shows($0) }
        case 3:
            guard let typed = ask("Tell me when the number reaches", placeholder: "100 or <=5") else { return nil }
            let atMost = typed.hasPrefix("<")
            guard let value = ScreenWatch.firstNumber(in: typed) else { return nil }
            return .reaches(value, atLeast: !atMost)
        default: return nil
        }
    }

    private static func ask(_ title: String, placeholder: String) -> String? {
        let alert = NSAlert()
        alert.messageText = title
        let field = NSTextField(frame: NSRect(x: 0, y: 0, width: 220, height: 24))
        field.placeholderString = placeholder
        alert.accessoryView = field
        alert.addButton(withTitle: "Watch")
        alert.addButton(withTitle: "Cancel")
        alert.window.initialFirstResponder = field
        NSApp.activate()
        guard alert.runModal() == .alertFirstButtonReturn else { return nil }
        let text = field.stringValue.trimmingCharacters(in: .whitespaces)
        return text.isEmpty ? nil : text
    }

    private func copy(_ text: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
    }

    private func tell(_ title: String, detail: String, symbol: String) {
        announce(StickyNotice(title: title, detail: detail, date: Date(), symbol: symbol, sourceName: "Screenshots", stays: 4))
    }
}

/// The menu's choice.
@MainActor
private final class RuleChooser: NSObject {
    var picked = -1

    @objc func pick(_ sender: NSMenuItem) {
        picked = sender.tag
    }
}
