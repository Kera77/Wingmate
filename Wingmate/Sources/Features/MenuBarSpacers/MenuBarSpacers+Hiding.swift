import AppKit

/// Hiding the icons left of the hiding space (spec MB-35…MB-38). macOS 27 leaves out a single item that
/// is too wide, which ended the old "one endless space" trick. So several invisible items, each well
/// under that limit, fill the free room left of the space: the icons behind them no longer fit, and macOS
/// puts them behind its own « button. When Wingmate quits they all come back.
extension MenuBarSpacerService {
    private static let knownKey = "menuBarKnownIcons"
    private static let positionKey = "NSStatusItem Preferred Position "

    /// Icons seen while the space was open; any other one is new (spec MB-38).
    private var knownIcons: Set<String> {
        get { Set(defaults.stringArray(forKey: Self.knownKey) ?? []) }
        set { if newValue != knownIcons { defaults.set(newValue.sorted(), forKey: Self.knownKey) } }
    }

    /// How many invisible items fill any of the displays, and how wide: macOS leaves out an item
    /// wider than half of a display, and beside a notch there is less room still.
    nonisolated static func fillerPlan(displayWidths: [CGFloat]) -> (count: Int, width: CGFloat) {
        guard let narrowest = displayWidths.min(), let widest = displayWidths.max(), narrowest > 0 else { return (0, 0) }
        let width = (narrowest / 4).rounded(.down)
        return (Int((widest / width).rounded(.up)), width)
    }

    private var fillerPlan: (count: Int, width: CGFloat) {
        Self.fillerPlan(displayWidths: NSScreen.screens.map(\.frame.width))
    }

    // MARK: - Open and closed

    func updateHiding() {
        guard let space = hidingSpace, !space.isOpen else {
            hidingTask?.cancel()
            hidingTask = nil
            removeFillers()
            if let space = hidingSpace { pin(space.id) } else if !hiddenIcons.isEmpty { hiddenIcons = [] }
            return
        }
        watchLaunches()
        guard fillers.isEmpty, hidingTask == nil else { return }
        hidingTask = Task { [weak self] in
            await self?.hide(behind: space.id)
            if !Task.isCancelled { self?.hidingTask = nil }
        }
    }

    /// Without a saved place macOS moves the space itself once the room runs out: a new one gets its place
    /// at the left end saved, as a ⌘-drag would (spec MB-35). The item is not remade for it: macOS 27 forgets
    /// a remade item's place and the space was put in anew every second, so nothing could be ⌘-dragged behind it.
    private func pin(_ id: UUID) {
        let key = Self.positionKey + Self.itemName(id)
        guard defaults.object(forKey: key) == nil, hidingTask == nil else { return }
        hidingTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(1))
            guard !Task.isCancelled, let self else { return }
            hidingTask = nil
            guard let span = place(of: id) else { return }
            defaults.set(Double(span.leading), forKey: key)
        }
    }

    /// Fillers left over from a quit or a crash: macOS would keep their names forever.
    func dropOldFillers() {
        for key in defaults.dictionaryRepresentation().keys where key.hasPrefix(Self.positionKey + "WingmateFiller-") {
            defaults.removeObject(forKey: key)
        }
    }

    private func hide(behind id: UUID) async {
        // A space just made (at launch) gets its place in the menu bar a moment later.
        if Date().timeIntervalSince(startedAt) < 3 || place(of: id) == nil { try? await Task.sleep(for: .seconds(1)) }
        let icons = await readIcons(everyApp: true)
        guard !Task.isCancelled else { return }
        if let icons { noteIconsBehind(icons, keepsAbsent: true) }
        guard let span = place(of: id) else { return giveUp("the space has no place") }
        guard await placeFillers(beside: id, near: span) else { return }
        if let icons { await dropStillShown(before: icons, space: id) }
        DiagnosticsLog.append("menubar", "hidden: \(hiddenIcons.count) icons, \(fillers.count) fillers")
    }

    /// Fills the room left of the space, in three tries at most (spec MB-42). False when cancelled or given up.
    private func placeFillers(beside id: UUID, near span: MenuBarSpan) async -> Bool {
        for attempt in 1...3 {
            guard let spot = await findSpot(beside: id, near: span) else { return false }
            addFillers(at: spot)
            await settle(id)
            guard !Task.isCancelled else { return false }
            // A filler right of the space pushes it left by its own width, an icon that changed sides by less.
            let moved = (place(of: id)?.trailing ?? .infinity) - span.trailing
            if fillersStand(beside: id), moved < (attempt < 3 ? 12 : fillerPlan.width) { return true }
            DiagnosticsLog.append("menubar", "missed: \(placesText(id)), moved \(moved), tried \(spot)")
            removeFillers()
            await settle(id)
            guard !Task.isCancelled else { return false }
        }
        giveUp("the fillers did not get beside the space")
        return false
    }

    /// macOS sorts the icons by a number it keeps to itself: the saved one can be another, and then an icon
    /// stood between the space and the fillers and stayed visible (spec MB-41). A narrow item put in at
    /// different numbers finds the one right beside the space. Nil when cancelled or given up.
    private func findSpot(beside id: UUID, near span: MenuBarSpan) async -> Double? {
        let saved = defaults.object(forKey: Self.positionKey + Self.itemName(id)) as? Double
        var search = MenuBarSpotSearch(first: lastSpot ?? (saved ?? Double(span.leading)) + 0.5)
        while let spot = search.spot {
            addFillers(at: spot, plan: (1, 1))
            await settle(id)
            guard !Task.isCancelled else { return nil }
            let isBeside = fillersStand(beside: id)
            let probe = fillers.first?.button?.window.flatMap(MenuBarSpan.init(window:))
            // Without a place it found no room, at the far left.
            let isLeft = probe.flatMap { probe in place(of: id).map(probe.isLeft(of:)) } ?? true
            removeFillers()
            await settle(id)
            guard !Task.isCancelled else { return nil }
            if isBeside {
                lastSpot = spot
                return spot
            }
            search.missed(isLeft: isLeft)
        }
        lastSpot = nil
        giveUp("no place found beside the space, \(placesText(id))")
        return nil
    }

    /// Waits until the space and the fillers stand still, 1.5 s at most.
    private func settle(_ id: UUID) async {
        var last = ""
        var still = 0
        for _ in 0..<30 where still < 4 {
            try? await Task.sleep(for: .milliseconds(50))
            guard !Task.isCancelled else { return }
            let now = placesText(id)
            still = now == last ? still + 1 : 0
            last = now
        }
    }

    private func giveUp(_ reason: String) {
        DiagnosticsLog.append("menubar", "not hidden: \(reason)")
        hidingTask = nil
        setOpen(true)
        hidingNote = "macOS did not let the icons be hidden"
    }

    // MARK: - Fillers

    private func addFillers(at spot: Double, plan: (count: Int, width: CGFloat)? = nil) {
        let plan = plan ?? fillerPlan
        for index in 0..<plan.count {
            // macOS remembers places by name and would put a known filler back where it was: always a new name.
            let name = "WingmateFiller-\(UUID().uuidString)"
            defaults.set(spot + Double(index) / 100, forKey: Self.positionKey + name)
            let item = NSStatusBar.system.statusItem(withLength: plan.width)
            item.autosaveName = name
            item.button?.title = ""
            item.button?.isEnabled = false
            item.button?.setAccessibilityElement(false)
            fillers.append(item)
        }
    }

    private func removeFillers() {
        misplacedLooks = 0
        for item in fillers {
            NSStatusBar.system.removeStatusItem(item)
            defaults.removeObject(forKey: Self.positionKey + item.autosaveName)
        }
        fillers = []
    }

    /// One of the fillers stands at the space's left side with no icon between them. macOS places the items
    /// that no longer fit 8 points further, at its « button; the narrowest icon takes 17 (spec MB-41).
    private func fillersStand(beside id: UUID) -> Bool {
        guard let space = place(of: id) else { return false }
        return fillers.contains { item in
            guard let span = item.button?.window.flatMap(MenuBarSpan.init(window:)) else { return false }
            return abs(span.trailing - space.leading) < 12
        }
    }

    /// For the log: the saved place and where the space and the fillers stand, from the display's right end.
    private func placesText(_ id: UUID) -> String {
        let saved = defaults.object(forKey: Self.positionKey + Self.itemName(id)) as? Double
        let spans = fillers.map { $0.button?.window.flatMap(MenuBarSpan.init(window:))?.trailing ?? -1 }
        return "saved \(saved ?? -1), space \(place(of: id)?.leading ?? -1), fillers \(spans)"
    }

    /// The space was ⌘-dragged elsewhere while closed, or the displays changed: hides again from there.
    func checkFillers() {
        guard let id = hidingSpace?.id, !fillers.isEmpty, hidingTask == nil else { return }
        let plan = fillerPlan
        let fits = plan.count == fillers.count && fillers.first?.length == plan.width
        misplacedLooks = fits && fillersStand(beside: id) ? 0 : misplacedLooks + 1
        guard misplacedLooks > 1 else { return }
        removeFillers()
        updateHiding()
    }

    // MARK: - The icons

    /// Every other icon in the menu bar; nil without the Accessibility permission.
    func readIcons(everyApp: Bool = false) async -> [MenuBarIconPlace]? {
        guard AXIsProcessTrusted() else { return nil }
        // Never Wingmate itself: its own accessibility waits for the main thread (spec DV-14).
        let apps = NSWorkspace.shared.runningApplications.compactMap { app -> MenuBarIconReader.App? in
            guard app.processIdentifier != getpid(), let bundleID = app.bundleIdentifier else { return nil }
            return .init(pid: app.processIdentifier, bundleID: bundleID, name: app.localizedName ?? bundleID)
        }
        let primaryMaxY = NSScreen.screens.first?.frame.maxY ?? 0
        let screens = NSScreen.screens.map { MenuBarSpace.topLeftFrame(of: $0.frame, primaryMaxY: primaryMaxY) }
        return await iconReader.read(apps, screens: screens, everyApp: everyApp) + ownIcons
    }

    /// The modules' icons of Wingmate itself.
    private var ownIcons: [MenuBarIconPlace] {
        let spaces = (Array(items.values) + fillers).compactMap { $0.button?.window }
        return NSApp.windows.compactMap { window in
            guard window.className == "NSStatusBarWindow", window.isVisible, !spaces.contains(window),
                  let span = MenuBarSpan(window: window)
            else { return nil }
            return MenuBarIconPlace(icon: MenuBarIcon(id: AppInfo.bundleIdentifier, name: "Wingmate"), span: span)
        }
    }

    /// Keeps the list of the icons behind the space (spec MB-37).
    /// - Parameter keepsAbsent: icons of apps not running now stay listed (after a login they start later).
    func noteIconsBehind(_ icons: [MenuBarIconPlace], keepsAbsent: Bool = false) {
        guard let space = hidingSpace.flatMap({ place(of: $0.id) }) else { return }
        let next = Self.iconsBehind(space, icons: icons, before: keepsAbsent ? hiddenIcons : [])
        if next != hiddenIcons { hiddenIcons = next }
        knownIcons.formUnion(icons.map(\.icon.id))
    }

    nonisolated static func iconsBehind(
        _ space: MenuBarSpan, icons: [MenuBarIconPlace], before: [MenuBarIcon]
    ) -> [MenuBarIcon] {
        let present = Set(icons.map(\.icon.id))
        var seen: Set<String> = []
        let behind = icons.filter { $0.isLeft(of: space) }.sorted { $0.span.leading > $1.span.leading }.map(\.icon)
        return (behind + before.filter { !present.contains($0.id) }).filter { seen.insert($0.id).inserted }
    }

    /// An icon never ⌘-dragged has no saved place: when the room runs out macOS moves it to the right of the
    /// space, where it stays visible (spec MB-38). Hidden ones keep telling their old place.
    private func dropStillShown(before: [MenuBarIconPlace], space id: UUID) async {
        guard let after = await readIcons(), !Task.isCancelled, let space = place(of: id) else { return }
        let shown = Self.stillShown(before: before, after: after, space: space)
        if !shown.isEmpty { hiddenIcons.removeAll { shown.contains($0.id) } }
    }

    nonisolated static func stillShown(before: [MenuBarIconPlace], after: [MenuBarIconPlace], space: MenuBarSpan) -> Set<String> {
        Set(after.filter { !before.contains($0) && space.isLeft(of: $0.span) }.map(\.icon.id))
    }

    // MARK: - New icons (spec MB-38)

    /// A new app's icon that ends up behind the closed space stays hidden, but is listed (spec MB-42).
    private func watchLaunches() {
        guard launchObserver == nil else { return }
        launchObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didLaunchApplicationNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                _ = Task {
                    for delay in [4, 12] {
                        try? await Task.sleep(for: .seconds(delay))
                        await self?.showNewIcons()
                    }
                }
            }
        }
    }

    private func showNewIcons() async {
        guard hidingSpace?.isOpen == false, hidingTask == nil, let icons = await readIcons() else { return }
        let known = knownIcons
        guard let id = hidingSpace?.id, let space = place(of: id) else { return }
        let new = icons.filter { !known.contains($0.icon.id) && !space.isLeft(of: $0.span) }.map(\.icon)
        guard !new.isEmpty, hidingSpace?.isOpen == false else { return }
        knownIcons.formUnion(new.map(\.id))
        hiddenIcons += new.filter { icon in !hiddenIcons.contains { $0.id == icon.id } }
        hidingNote = "New: " + Set(new.map(\.name)).sorted().joined(separator: ", ")
    }
}

/// Steps toward the number at which an item lands right beside the space (spec MB-41). macOS renumbers the
/// space when an item lands right of it, so no bound found earlier is kept: the search follows it (spec MB-42).
struct MenuBarSpotSearch {
    private(set) var spot: Double?
    private var step = 1.0
    private var wasLeft: Bool?
    private var hasTurned = false
    private var sameWay = 0
    private var tries = 0

    init(first: Double) { spot = first }

    /// - Parameter isLeft: the item landed left of the space, with an icon between them.
    mutating func missed(isLeft: Bool) {
        guard let tried = spot else { return }
        tries += 1
        if let wasLeft, wasLeft != isLeft {
            hasTurned = true
            sameWay = 0
            step = max(step / 2, 0.005)
        } else {
            sameWay += 1
            // Far away, or the space moved on since the last turn.
            if !hasTurned || sameWay > 1 { step *= 2 }
        }
        wasLeft = isLeft
        spot = tries < 40 ? max(tried + (isLeft ? -step : step), 0) : nil
    }
}
