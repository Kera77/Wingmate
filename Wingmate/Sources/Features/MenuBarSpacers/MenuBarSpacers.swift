import AppKit
import Observation

/// An empty place, a line or dots among the menu bar icons (spec MB-1…MB-6, MB-13).
struct MenuBarSpacer: Codable, Identifiable, Equatable, Sendable {
    enum Style: String, Codable, CaseIterable, Sendable {
        case empty = "Empty"
        case line = "Line"
        case dot = "Dot"
        case dots = "Dots"
        case doubleLine = "Double line"
        /// Points at the hidden icons; only for a hiding space (spec MB-36).
        case arrow = "Arrow"

        static func choices(hiding: Bool) -> [Style] { hiding ? [.arrow] + allCases.dropLast() : allCases.dropLast() }
    }

    enum Width: String, Codable, CaseIterable, Sendable {
        case small = "Small"
        case medium = "Medium"
        case large = "Large"

        var points: CGFloat {
            switch self {
            case .small: 8
            case .medium: 16
            case .large: 32
            }
        }
    }

    var id = UUID()
    var style: Style = .empty
    var width: Width = .medium
    /// Hidden while no menu bar icon stands left of it (spec MB-14).
    var hidesWhenAlone = false
    /// The menu bar icons left of it are hidden while it is closed (spec MB-35).
    var hidesIcons = false
    /// A hiding space is open: the icons behind it show.
    var isOpen = true

    init() {}

    // Spaces saved before MB-14 and MB-35 lack the later fields.
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(UUID.self, forKey: .id)
        style = (try? container.decode(Style.self, forKey: .style)) ?? .empty
        width = (try? container.decode(Width.self, forKey: .width)) ?? .medium
        hidesWhenAlone = (try? container.decode(Bool.self, forKey: .hidesWhenAlone)) ?? false
        hidesIcons = (try? container.decode(Bool.self, forKey: .hidesIcons)) ?? false
        isOpen = (try? container.decode(Bool.self, forKey: .isOpen)) ?? true
    }
}

/// Keeps one status item per spacer. Their places are the system's: ⌘-drag moves them, and the
/// system remembers where (spec MB-3).
@MainActor
@Observable
final class MenuBarSpacerService: NSObject {
    static let shared = MenuBarSpacerService()

    private static let key = "menuBarSpacers"
    private(set) var spacers: [MenuBarSpacer] {
        didSet {
            if let data = try? JSONEncoder().encode(spacers) { defaults.set(data, forKey: Self.key) }
            if isStarted { sync() }
        }
    }

    let defaults: UserDefaults
    /// Icons behind the hiding space: hidden while it is closed (spec MB-37).
    var hiddenIcons: [MenuBarIcon] = [] {
        didSet { if let data = try? JSONEncoder().encode(hiddenIcons) { defaults.set(data, forKey: Self.hiddenKey) } }
    }
    /// Why the icons could not be hidden, or which new icon opened the space (spec MB-38).
    var hidingNote: String?

    /// The invisible items that take the room of the hidden icons (spec MB-35).
    @ObservationIgnored var fillers: [NSStatusItem] = []
    @ObservationIgnored var hidingTask: Task<Void, Never>?
    @ObservationIgnored var launchObserver: (any NSObjectProtocol)?
    /// Looks in a row at which the fillers did not stand beside the space.
    @ObservationIgnored var misplacedLooks = 0
    @ObservationIgnored let iconReader = MenuBarIconReader()
    @ObservationIgnored private(set) var items: [UUID: NSStatusItem] = [:]
    @ObservationIgnored private var isStarted = false
    @ObservationIgnored private(set) var startedAt = Date.distantPast
    /// Spaces hidden now because nothing stands left of them (spec MB-14).
    @ObservationIgnored private var alone: Set<UUID> = []
    @ObservationIgnored private var lookTimer: Poller?
    @ObservationIgnored private var isLooking = false

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        spacers = defaults.data(forKey: Self.key).flatMap { try? JSONDecoder().decode([MenuBarSpacer].self, from: $0) } ?? []
        hiddenIcons = defaults.data(forKey: Self.hiddenKey)
            .flatMap { try? JSONDecoder().decode([MenuBarIcon].self, from: $0) } ?? []
        super.init()
    }

    func start() {
        guard !isStarted else { return }
        isStarted = true
        startedAt = Date()
        sync()
    }

    /// The one hiding space, if there is one (spec MB-35).
    var hidingSpace: MenuBarSpacer? { spacers.first(where: \.hidesIcons) }

    /// A hiding space starts open, so icons can be ⌘-dragged behind it; there is one at most.
    @discardableResult
    func add(hidingIcons: Bool = false) -> MenuBarSpacer {
        if hidingIcons, let hidingSpace { return hidingSpace }
        var spacer = MenuBarSpacer()
        spacer.hidesIcons = hidingIcons
        if hidingIcons { spacer.style = .arrow }
        spacers.append(spacer)
        return spacer
    }

    func remove(_ id: UUID) {
        spacers.removeAll { $0.id == id }
    }

    func setStyle(_ style: MenuBarSpacer.Style, of id: UUID) {
        guard let index = spacers.firstIndex(where: { $0.id == id }) else { return }
        spacers[index].style = style
    }

    func setWidth(_ width: MenuBarSpacer.Width, of id: UUID) {
        guard let index = spacers.firstIndex(where: { $0.id == id }) else { return }
        spacers[index].width = width
    }

    func setHidesWhenAlone(_ hides: Bool, of id: UUID) {
        guard let index = spacers.firstIndex(where: { $0.id == id }) else { return }
        spacers[index].hidesWhenAlone = hides
    }

    /// Shows or hides the icons behind the hiding space (spec MB-35).
    func setOpen(_ open: Bool) {
        guard let index = spacers.firstIndex(where: \.hidesIcons), spacers[index].isOpen != open else { return }
        hidingNote = nil
        spacers[index].isOpen = open
    }

    // MARK: - Status items

    private func sync() {
        // The Dev window leaves plain spaces to the installed app; a hiding one can be tried (spec U-15, MB-35).
        let spacers = AppInfo.isDevWindow ? spacers.filter(\.hidesIcons) : spacers
        let wanted = Set(spacers.map(\.id))
        for (id, item) in items where !wanted.contains(id) {
            NSStatusBar.system.removeStatusItem(item)
            items[id] = nil
        }
        alone = alone.filter { id in spacers.contains { $0.id == id && $0.hidesWhenAlone } }
        for spacer in spacers {
            let item = items[spacer.id] ?? makeItem(for: spacer)
            items[spacer.id] = item
            item.length = alone.contains(spacer.id) ? 0 : spacer.width.points
            item.button?.image = Self.image(for: spacer.style, isOpen: spacer.isOpen)
            item.button?.imagePosition = .imageOnly
            if spacer.hidesIcons {
                // A click opens and closes it; its menu comes with a right or ⌥ click (spec MB-36).
                item.button?.target = self
                item.button?.action = #selector(hidingSpaceClicked(_:))
                item.button?.sendAction(on: [.leftMouseUp, .rightMouseUp])
                item.button?.toolTip = spacer.isOpen ? "Hide the icons left of this" : "Show the hidden icons"
                item.button?.setAccessibilityLabel(spacer.isOpen ? "Hide menu bar icons" : "Show hidden menu bar icons")
            } else {
                item.menu = menu(for: spacer)
            }
        }
        updateHiding()
        updateLookTimer()
    }

    @objc private func hidingSpaceClicked(_ button: NSStatusBarButton) {
        guard let spacer = hidingSpace else { return }
        let event = NSApp.currentEvent
        if event?.type == .rightMouseUp || event?.modifierFlags.isDisjoint(with: [.option, .control]) == false {
            menu(for: spacer).popUp(positioning: nil, at: NSPoint(x: 0, y: button.bounds.height + 4), in: button)
        } else {
            setOpen(!spacer.isOpen)
        }
    }

    // MARK: Looking at the icons (spec MB-14, MB-37)

    private func updateLookTimer() {
        let wanted = spacers.contains { $0.hidesWhenAlone || $0.hidesIcons }
        if wanted, lookTimer == nil {
            lookTimer = Poller.start(every: 2) { [weak self] in self?.look() }
            look()
        } else if !wanted {
            lookTimer?.invalidate()
            lookTimer = nil
        }
    }

    private func look() {
        checkFillers()
        // The closed space's icons are not read: macOS keeps telling their old places.
        let readsHiding = hidingSpace?.isOpen == true && hidingTask == nil
        guard !isLooking, readsHiding || spacers.contains(where: \.hidesWhenAlone) else { return }
        isLooking = true
        Task {
            let icons = await readIcons()
            isLooking = false
            guard let icons else { return }
            checkAlone(icons)
            if hidingSpace?.isOpen == true, hidingTask == nil { noteIconsBehind(icons) }
        }
    }

    /// Hides the spaces that have no other menu bar icon left of them, shows them again when one comes.
    private func checkAlone(_ icons: [MenuBarIconPlace]) {
        let next = Set(spacers.filter(\.hidesWhenAlone).map(\.id).filter { id in
            guard let place = place(of: id) else { return false }
            return !icons.contains { $0.isLeft(of: place) }
        })
        guard next != alone else { return }
        alone = next
        sync()
    }

    /// Where a space stands, measured from the right end of its menu bar.
    func place(of id: UUID) -> MenuBarSpan? {
        items[id]?.button?.window.flatMap(MenuBarSpan.init(window:))
    }

    /// Puts a space's item in the menu bar anew, at its saved place.
    func remakeItem(_ id: UUID) {
        if let item = items.removeValue(forKey: id) {
            let key = "NSStatusItem Preferred Position " + Self.itemName(id)
            let saved = defaults.object(forKey: key)
            NSStatusBar.system.removeStatusItem(item)
            // Removing an item may forget its place.
            defaults.set(saved, forKey: key)
        }
        sync()
    }

    private func makeItem(for spacer: MenuBarSpacer) -> NSStatusItem {
        let item = NSStatusBar.system.statusItem(withLength: spacer.width.points)
        // The place the user ⌘-drags it to is kept under this name (spec MB-3).
        item.autosaveName = Self.itemName(spacer.id)
        item.button?.title = ""
        item.button?.setAccessibilityLabel("Menu bar space")
        return item
    }

    static func itemName(_ id: UUID) -> String { "WingmateSpacer-\(id.uuidString)" }
    private static let hiddenKey = "menuBarHiddenIcons"

    /// A click on a space (either button): its style, width, another space, or removing it (spec MB-4).
    private func menu(for spacer: MenuBarSpacer) -> NSMenu {
        let menu = NSMenu()
        if spacer.hidesIcons { addHidingItems(to: menu, isOpen: spacer.isOpen) }
        let styleItem = NSMenuItem(title: "Style", action: nil, keyEquivalent: "")
        let styles = NSMenu()
        for style in MenuBarSpacer.Style.choices(hiding: spacer.hidesIcons) {
            let entry = item(style.rawValue, #selector(chooseStyle(_:)), value: [spacer.id.uuidString, style.rawValue])
            entry.state = spacer.style == style ? .on : .off
            styles.addItem(entry)
        }
        styleItem.submenu = styles
        menu.addItem(styleItem)
        let widthItem = NSMenuItem(title: "Width", action: nil, keyEquivalent: "")
        let widths = NSMenu()
        for width in MenuBarSpacer.Width.allCases {
            let entry = item(width.rawValue, #selector(chooseWidth(_:)), value: [spacer.id.uuidString, width.rawValue])
            entry.state = spacer.width == width ? .on : .off
            widths.addItem(entry)
        }
        widthItem.submenu = widths
        menu.addItem(widthItem)
        if !spacer.hidesIcons {
            let alone = item("Hide When Nothing Is Left of It", #selector(toggleAlone(_:)), value: [spacer.id.uuidString])
            alone.state = spacer.hidesWhenAlone ? .on : .off
            menu.addItem(alone)
        }
        menu.addItem(.separator())
        menu.addItem(item("Add Space", #selector(addSpace(_:)), value: []))
        if hidingSpace == nil { menu.addItem(item("Add Hiding Space", #selector(addHidingSpace(_:)), value: [])) }
        menu.addItem(item("Remove Space", #selector(removeSpace(_:)), value: [spacer.id.uuidString]))
        menu.addItem(.separator())
        let hint = NSMenuItem(title: "⌘-drag to move it", action: nil, keyEquivalent: "")
        hint.isEnabled = false
        menu.addItem(hint)
        return menu
    }

    private func item(_ title: String, _ action: Selector, value: [String]) -> NSMenuItem {
        let entry = NSMenuItem(title: title, action: action, keyEquivalent: "")
        entry.target = self
        entry.representedObject = value
        return entry
    }

    /// Open or close, and what stands behind the space (spec MB-36, MB-37).
    private func addHidingItems(to menu: NSMenu, isOpen: Bool) {
        menu.addItem(item(isOpen ? "Hide Icons" : "Show Hidden Icons", #selector(toggleOpen(_:)), value: []))
        var lines = [hiddenIcons.isEmpty ? "No icons behind it" : isOpen ? "Behind it:" : "Hidden now:"]
        lines += hiddenIcons.map { "   \($0.name)" }
        if let hidingNote { lines.append(hidingNote) }
        for line in lines {
            let entry = NSMenuItem(title: line, action: nil, keyEquivalent: "")
            entry.isEnabled = false
            menu.addItem(entry)
        }
        menu.addItem(.separator())
    }

    @objc private func toggleOpen(_ sender: NSMenuItem) {
        setOpen(hidingSpace?.isOpen == false)
    }

    @objc private func addHidingSpace(_ sender: NSMenuItem) {
        add(hidingIcons: true)
    }

    @objc private func chooseStyle(_ sender: NSMenuItem) {
        guard let (id, raw) = Self.pair(sender), let style = MenuBarSpacer.Style(rawValue: raw) else { return }
        setStyle(style, of: id)
    }

    @objc private func chooseWidth(_ sender: NSMenuItem) {
        guard let (id, raw) = Self.pair(sender), let width = MenuBarSpacer.Width(rawValue: raw) else { return }
        setWidth(width, of: id)
    }

    @objc private func toggleAlone(_ sender: NSMenuItem) {
        guard let raw = (sender.representedObject as? [String])?.first, let id = UUID(uuidString: raw),
              let spacer = spacers.first(where: { $0.id == id })
        else { return }
        setHidesWhenAlone(!spacer.hidesWhenAlone, of: id)
    }

    @objc private func addSpace(_ sender: NSMenuItem) {
        add()
    }

    @objc private func removeSpace(_ sender: NSMenuItem) {
        guard let raw = (sender.representedObject as? [String])?.first, let id = UUID(uuidString: raw) else { return }
        remove(id)
    }

    private static func pair(_ sender: NSMenuItem) -> (UUID, String)? {
        guard let values = sender.representedObject as? [String], values.count == 2,
              let id = UUID(uuidString: values[0])
        else { return nil }
        return (id, values[1])
    }
}
