import AppKit
import SwiftUI

/// One line of the Keep Awake menu, drawn as a SwiftUI context menu or an AppKit menu (spec KA-3).
struct KeepAwakeMenuEntry: Identifiable {
    enum Kind { case header, action, separator }

    let id: Int
    let kind: Kind
    let title: String
    var isChecked = false
    var action: @MainActor () -> Void = {}

    @MainActor
    static func entries(_ keepAwake: KeepAwake = .shared, now: Date = Date()) -> [KeepAwakeMenuEntry] {
        var lines: [KeepAwakeMenuEntry] = []
        func add(_ kind: Kind, _ title: String = "", checked: Bool = false, _ action: @escaping @MainActor () -> Void = {}) {
            lines.append(KeepAwakeMenuEntry(id: lines.count, kind: kind, title: title, isChecked: checked, action: action))
        }
        let left = keepAwake.until.map { " · \(KeepAwakeLength.remaining($0.timeIntervalSince(now))) left" } ?? ""
        add(.header, keepAwake.isOn ? "Keep Awake on\(left)" : "Keep Awake")
        if let level = keepAwake.batteryBelowLimit {
            add(.header, "Battery below \(keepAwake.settings.keepAwakeBatteryLimit)% (\(level)%)")
        }
        var choices = KeepAwakeLength.presets
        if let custom = keepAwake.lastCustom, !choices.contains(custom) { choices.append(custom) }
        for length in choices {
            let isCustom = !KeepAwakeLength.presets.contains(length)
            add(.action, isCustom ? "Custom: \(length.title)" : length.title, checked: keepAwake.length == length) {
                keepAwake.start(length)
            }
        }
        add(.action, "Custom…") { KeepAwakeCustomPrompt.ask() }
        for length in [KeepAwakeLength.untilTimerEnds, .untilSessionsEnd, .indefinitely] {
            add(.action, length.title, checked: keepAwake.length == length) { keepAwake.start(length) }
        }
        if keepAwake.isOn {
            add(.separator)
            if keepAwake.until != nil { add(.action, "+30 min") { keepAwake.extend(minutes: 30) } }
            add(.action, "Turn Off") { keepAwake.stop(.hand) }
        }
        return lines
    }
}

/// The menu as SwiftUI context-menu items (right-click on the button or the tile, spec KA-3).
struct KeepAwakeMenuItems: View {
    var keepAwake: KeepAwake

    var body: some View {
        ForEach(KeepAwakeMenuEntry.entries(keepAwake)) { entry in
            switch entry.kind {
            case .header: Text(entry.title)
            case .separator: Divider()
            case .action:
                Button { entry.action() } label: {
                    if entry.isChecked { Label(entry.title, systemImage: "checkmark") } else { Text(entry.title) }
                }
            }
        }
    }
}

/// The same menu as an AppKit menu below the button, for a click (spec KA-13).
@MainActor
final class KeepAwakeMenuBuilder: NSObject {
    private var actions: [@MainActor () -> Void] = []

    func popUp(below view: NSView?) {
        let menu = NSMenu()
        menu.autoenablesItems = false
        for entry in KeepAwakeMenuEntry.entries() {
            switch entry.kind {
            case .header: menu.addItem(.sectionHeader(title: entry.title))
            case .separator: menu.addItem(.separator())
            case .action:
                let item = NSMenuItem(title: entry.title, action: #selector(choose(_:)), keyEquivalent: "")
                item.target = self
                item.tag = actions.count
                item.state = entry.isChecked ? .on : .off
                actions.append(entry.action)
                menu.addItem(item)
            }
        }
        menu.popUp(positioning: nil, at: MenuAnchor.point(below: view, menuWidth: menu.size.width), in: nil)
        withExtendedLifetime(self) {}
    }

    @objc private func choose(_ sender: NSMenuItem) {
        guard actions.indices.contains(sender.tag) else { return }
        actions[sender.tag]()
    }
}

/// "Custom…": a small window with one field, 1 minute to 24 hours (spec KA-4).
@MainActor
enum KeepAwakeCustomPrompt {
    static func ask() {
        // After the menu has closed.
        DispatchQueue.main.async {
            MainActor.assumeIsolated { show() }
        }
    }

    private static func show() {
        let alert = NSAlert()
        alert.messageText = "Keep Awake for…"
        alert.informativeText = "For example 45m, 1h 30m, or 90 (minutes). 1 minute to 24 hours."
        alert.addButton(withTitle: "Start")
        alert.addButton(withTitle: "Cancel")
        let field = NSTextField(frame: NSRect(x: 0, y: 18, width: 240, height: 24))
        field.placeholderString = "45m"
        if let last = KeepAwake.shared.lastCustom, case .minutes(let minutes) = last { field.stringValue = "\(minutes)" }
        let error = NSTextField(labelWithString: "")
        error.frame = NSRect(x: 0, y: 0, width: 240, height: 16)
        error.textColor = .systemRed
        error.font = .systemFont(ofSize: NSFont.smallSystemFontSize)
        let box = NSView(frame: NSRect(x: 0, y: 0, width: 240, height: 42))
        box.addSubview(field)
        box.addSubview(error)
        alert.accessoryView = box
        let checker = CustomFieldChecker(start: alert.buttons[0], error: error)
        field.delegate = checker
        checker.check(field.stringValue)
        alert.window.initialFirstResponder = field
        NSApp.activate()
        let answer = withExtendedLifetime(checker) { alert.runModal() }
        guard answer == .alertFirstButtonReturn, let length = KeepAwakeLength.custom(from: field.stringValue) else { return }
        KeepAwake.shared.start(length, isCustom: true)
    }
}

/// Greys out Start and says why while the typed length is wrong (spec KA-4).
@MainActor
private final class CustomFieldChecker: NSObject, NSTextFieldDelegate {
    private let start: NSButton
    private let error: NSTextField

    init(start: NSButton, error: NSTextField) {
        self.start = start
        self.error = error
    }

    func controlTextDidChange(_ notification: Notification) {
        guard let field = notification.object as? NSTextField else { return }
        check(field.stringValue)
    }

    func check(_ text: String) {
        let valid = KeepAwakeLength.custom(from: text) != nil
        start.isEnabled = valid
        let empty = text.trimmingCharacters(in: .whitespaces).isEmpty
        error.stringValue = valid || empty ? "" : "Type 1 minute to 24 hours, like 45m or 1h 30m."
    }
}
