import AppKit
import ApplicationServices

/// A menu bar icon of any app, as the list of hidden icons names it (spec MB-37).
struct MenuBarIcon: Codable, Hashable, Identifiable, Sendable {
    /// The app's bundle identifier, for macOS's own items with the item's identifier.
    let id: String
    let name: String
}

/// A stretch of a menu bar, measured from its display's right end: the icons stand in the same
/// order on every display, so places read on different displays still compare.
struct MenuBarSpan: Equatable, Sendable {
    let trailing: CGFloat
    let leading: CGFloat

    init(trailing: CGFloat, leading: CGFloat) {
        self.trailing = trailing
        self.leading = leading
    }

    init(frame: CGRect, screen: CGRect) {
        self.init(trailing: screen.maxX - frame.maxX, leading: screen.maxX - frame.minX)
    }

    @MainActor
    init?(window: NSWindow) {
        guard let screen = window.screen else { return nil }
        self.init(frame: window.frame, screen: screen.frame)
    }

    func isLeft(of other: MenuBarSpan) -> Bool { trailing >= other.leading - 1 }
}

struct MenuBarIconPlace: Equatable, Sendable {
    let icon: MenuBarIcon
    let span: MenuBarSpan

    func isLeft(of space: MenuBarSpan) -> Bool { span.isLeft(of: space) }
}

/// Reads the menu bar icons of the other apps through Accessibility: since macOS 27 one process
/// draws the whole menu bar, the icons have no windows of their own to list.
actor MenuBarIconReader {
    struct App: Sendable {
        let pid: pid_t
        let bundleID: String
        let name: String
    }

    /// Apps found to have icons, and those asked already: asking every app each time is slow.
    private var holders: Set<pid_t> = []
    private var asked: Set<pid_t> = []
    private var reads = 0

    /// - Parameter screens: the displays, top-left coordinates.
    func read(_ apps: [App], screens: [CGRect], everyApp: Bool) -> [MenuBarIconPlace] {
        reads += 1
        // An app may add its icon later: all are asked again about every minute.
        if everyApp || reads % 30 == 0 { asked = [] }
        let running = Set(apps.map(\.pid))
        asked.formIntersection(running)
        holders.formIntersection(running)
        var found: [MenuBarIconPlace] = []
        for app in apps where holders.contains(app.pid) || !asked.contains(app.pid) {
            let places = icons(of: app, screens: screens)
            asked.insert(app.pid)
            if places.isEmpty { holders.remove(app.pid) } else { holders.insert(app.pid) }
            found += places
        }
        return found
    }

    private func icons(of app: App, screens: [CGRect]) -> [MenuBarIconPlace] {
        let element = AXUIElementCreateApplication(app.pid)
        AXUIElementSetMessagingTimeout(element, 0.2)
        guard let bar = value(element, kAXExtrasMenuBarAttribute), CFGetTypeID(bar) == AXUIElementGetTypeID() else { return [] }
        // swiftlint:disable:next force_cast
        let items = value(bar as! AXUIElement, kAXChildrenAttribute) as? [AXUIElement] ?? []
        return items.compactMap { item in
            guard let frame = frame(of: item),
                  let screen = screens.first(where: { $0.contains(CGPoint(x: frame.midX, y: frame.midY)) })
            else { return nil }
            return MenuBarIconPlace(icon: icon(item, of: app), span: MenuBarSpan(frame: frame, screen: screen))
        }
    }

    /// macOS's own items share an owner, so each goes by its identifier and description.
    private func icon(_ item: AXUIElement, of app: App) -> MenuBarIcon {
        guard app.bundleID.hasPrefix("com.apple.") else { return MenuBarIcon(id: app.bundleID, name: app.name) }
        let inner = (value(item, kAXChildrenAttribute) as? [AXUIElement])?.first
        let elements = [item] + (inner.map { [$0] } ?? [])
        func text(_ attribute: String) -> String? {
            elements.lazy.compactMap { self.value($0, attribute) as? String }.first { !$0.isEmpty }
        }
        let identifier = text(kAXIdentifierAttribute)
        return MenuBarIcon(
            id: app.bundleID + (identifier.map { "/" + $0 } ?? ""),
            name: text(kAXDescriptionAttribute) ?? text(kAXTitleAttribute) ?? app.name
        )
    }

    private func value(_ element: AXUIElement, _ attribute: String) -> CFTypeRef? {
        var value: CFTypeRef?
        return AXUIElementCopyAttributeValue(element, attribute as CFString, &value) == .success ? value : nil
    }

    private func frame(of element: AXUIElement) -> CGRect? {
        guard let position = value(element, kAXPositionAttribute), CFGetTypeID(position) == AXValueGetTypeID(),
              let size = value(element, kAXSizeAttribute), CFGetTypeID(size) == AXValueGetTypeID()
        else { return nil }
        var point = CGPoint.zero
        var extent = CGSize.zero
        // swiftlint:disable force_cast
        guard AXValueGetValue(position as! AXValue, .cgPoint, &point),
              AXValueGetValue(size as! AXValue, .cgSize, &extent), extent.width > 0
        else { return nil }
        // swiftlint:enable force_cast
        return CGRect(origin: point, size: extent)
    }
}
