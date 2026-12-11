import AppKit
import SwiftUI

/// The Automations button beside the notch: blue while the rules run; its menu switches them all,
/// each rule, and opens the settings page (spec AU-10).
struct AutomationMenu: View {
    var service: AutomationService
    let openSettings: () -> Void
    @State private var anchor = MenuAnchor()

    nonisolated static let symbol = "bolt.horizontal.circle.fill"

    var body: some View {
        Button {
            AutomationMenuBuilder(service: service, openSettings: openSettings).popUp(below: anchor.view)
        } label: {
            Image(systemName: Self.symbol)
                // A round symbol looks smaller than its neighbours at the same size (spec AU-10).
                .font(.notch(size: 13.5, weight: .semibold))
                .frame(width: TrailingControlsMetrics.buttonWidth, height: 22)
                .foregroundStyle(service.isEnabled ? ClaudeUsageView.blue : Color.white.level(0.45))
                .contentShape(Rectangle())
        }
        .buttonStyle(.notch)
        .notchHover(.capsule)
        .background(MenuAnchorView(anchor: anchor))
        .accessibilityLabel("Automations")
    }
}

@MainActor
final class AutomationMenuBuilder: NSObject {
    private let service: AutomationService
    private let openSettings: () -> Void
    private var actions: [() -> Void] = []

    init(service: AutomationService, openSettings: @escaping () -> Void) {
        self.service = service
        self.openSettings = openSettings
    }

    func popUp(below view: NSView?) {
        let menu = NSMenu()
        menu.autoenablesItems = false
        item("Automations on", isOn: service.isEnabled, in: menu) { [service] in service.isEnabled.toggle() }
        menu.addItem(.separator())
        menu.addItem(.sectionHeader(title: "Rules"))
        if service.rules.isEmpty {
            let empty = NSMenuItem(title: "No rules yet", action: nil, keyEquivalent: "")
            empty.isEnabled = false
            menu.addItem(empty)
        }
        for rule in service.rules {
            let item = item(AutomationService.title(of: rule), isOn: rule.isOn, in: menu) { [service] in
                guard let index = service.rules.firstIndex(where: { $0.id == rule.id }) else { return }
                service.rules[index].isOn.toggle()
            }
            item.isEnabled = service.isEnabled
        }
        menu.addItem(.separator())
        item("Automation settings…", isOn: false, in: menu, action: openSettings)
        menu.popUp(positioning: nil, at: MenuAnchor.point(below: view, menuWidth: menu.size.width), in: nil)
        withExtendedLifetime(self) {}
    }

    @discardableResult
    private func item(_ title: String, isOn: Bool, in menu: NSMenu, action: @escaping () -> Void) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: #selector(choose(_:)), keyEquivalent: "")
        item.target = self
        item.tag = actions.count
        item.state = isOn ? .on : .off
        actions.append(action)
        menu.addItem(item)
        return item
    }

    @objc private func choose(_ sender: NSMenuItem) {
        guard actions.indices.contains(sender.tag) else { return }
        actions[sender.tag]()
    }
}
