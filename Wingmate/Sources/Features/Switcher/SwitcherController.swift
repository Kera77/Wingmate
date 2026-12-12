import AppKit
import Carbon.HIToolbox
import Observation

/// The window switcher's state (spec AS-1…AS-11): opened by its shortcut or a swipe, it lists
/// the windows in the notch; the key again, the arrows or the fingers move the choice; letting
/// go switches (or, with Hold, a click or Return does); Escape cancels.
@MainActor
@Observable
final class SwitcherController {
    private(set) var isShown = false
    private(set) var items: [SwitcherItem] = []
    private(set) var selection = 0
    /// Window previews by window id, filled in after opening (spec AS-7).
    var previews: [CGWindowID: NSImage] = [:]

    let settings: SwitcherSettings
    /// The module switcher on a swipe up (spec QS-1).
    @ObservationIgnored private(set) lazy var modules = ModuleSwitcher(settings: settings)
    /// Shows or hides the switcher in the notch.
    @ObservationIgnored var present: (Bool) -> Void = { _ in }
    /// The display under the pointer, for "only this display" (spec AS-3).
    @ObservationIgnored var displayFrame: () -> CGRect? = { nil }

    private static let signature: OSType = 0x4459_5357 // "DYSW"
    @ObservationIgnored private var handler: EventHandlerRef?
    @ObservationIgnored private var permanent: [EventHotKeyRef] = []
    @ObservationIgnored private var temporary: [EventHotKeyRef] = []
    @ObservationIgnored private var releaseTimer: Timer?
    @ObservationIgnored private var heldModifiers: UInt32 = 0
    @ObservationIgnored private var isHolding = false
    @ObservationIgnored private var swipeStart = 0
    @ObservationIgnored private var lastTravel = 0.0
    @ObservationIgnored private var observer: ChangeObservation?
    @ObservationIgnored private var registered: KeyShortcut?
    /// A swipe's list, not shown yet: it drops down after `settings.showDelay` (spec AS-16).
    @ObservationIgnored private var isPending = false
    @ObservationIgnored private var showTimer: Timer?
    /// The last previews taken, shown at once on the next opening until fresh ones come (spec AS-24).
    @ObservationIgnored private var previewCache: [CGWindowID: NSImage] = [:]
    @ObservationIgnored private var shownAt = Date.distantPast
    /// When the list was readied on touch.
    @ObservationIgnored private var lastWarm = Date.distantPast
    @ObservationIgnored private var lastSwipe = Date.distantPast

    private enum Action: UInt32 {
        case open = 1, back, left, right, cancel, cancelPlain, close, minimize, quit, hide, confirm
    }

    init(settings: SwitcherSettings) {
        self.settings = settings
    }

    var selected: SwitcherItem? { items.indices.contains(selection) ? items[selection] : nil }

    func start() {
        installHandler()
        observer = observeChanges { [settings] in _ = (settings.isOn, settings.shortcut) } onChange: { [weak self] in
            self?.registerShortcut()
        }
        registerShortcut()
        AppIconCache.startWarming()
        AppWaker.start { [settings] in settings.isOn }
        // The unseen list is filled once after the launch, so not even the first opening builds it (spec AS-30).
        Task { [weak self] in
            try? await Task.sleep(for: .seconds(3))
            self?.warmUp()
        }
    }

    // MARK: - Opening and moving

    /// Lists the windows and shows them; the second one is chosen, so one step goes back to the
    /// previous window (spec AS-2).
    func open() {
        guard prepare() else { return }
        show()
    }

    /// Lists the windows and chooses the way back, without showing them.
    private func prepare() -> Bool {
        guard settings.isOn, !isShown, !isPending else { return false }
        let started = Date()
        defer { Self.noteIfSlow(since: started) }
        // Nothing covered enough (e.g. the front app has no window over the others after a
        // pause): every window instead, so a swipe always switches (spec AS-27).
        if load() { DiagnosticsLog.append("spaces", "switcher: nothing covered, all windows listed") }
        return !items.isEmpty
    }

    private func show() {
        isPending = false
        showTimer?.invalidate()
        showTimer = nil
        isShown = true
        shownAt = Date()
        present(true)
        if settings.showsPreviews { capturePreviews(items) }
    }

    func move(by step: Int) {
        guard !items.isEmpty else { return }
        selection = (selection + step % items.count + items.count) % items.count
    }

    func choose(_ index: Int) {
        guard items.indices.contains(index) else { return }
        selection = index
    }

    /// Switches to the chosen window, or only closes.
    func finish(switching: Bool) {
        guard isShown else { return }
        let chosen = selected
        isShown = false
        isHolding = false
        releaseTimer?.invalidate()
        releaseTimer = nil
        unregisterTemporary()
        present(false)
        if switching, let chosen {
            // At once: no wait for the notch to close (spec AS-25).
            SwitcherWindows.activate(chosen)
        }
    }

    /// A click on an entry switches to it (spec AS-10).
    func pick(_ index: Int) {
        choose(index)
        finish(switching: true)
    }

    // MARK: - Swipe (spec AS-11)

    /// The list is ready at once, but drops down only if the fingers stay longer than
    /// `settings.showDelay`; a quicker swipe just switches (spec AS-16).
    func swipeBegan(latency: Double = 0) {
        let idle = Date().timeIntervalSince(lastSwipe)
        lastSwipe = Date()
        // How long the gesture took to be recognised, and after how long a pause (spec AS-24).
        DiagnosticsLog.append(
            "spaces", "switcher swipe began: \(Int(latency * 1000)) ms after touch, idle \(idle > 3600 ? ">1h" : "\(Int(idle)) s")"
        )
        guard settings.isOn, prepare() else { return }
        swipeStart = selection
        lastTravel = 0
        let delay = settings.showDelay
        guard delay > 0 else { return show() }
        isPending = true
        showTimer = Timer.scheduledTimer(withTimeInterval: delay, repeats: false) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self, self.isPending else { return }
                self.show()
            }
        }
    }

    /// `travel` in trackpad widths since the swipe began; one window per `settings.swipeStep`.
    /// Only the choice moves until the fingers lift, and it stops at either end (spec AS-11b).
    func swipeMoved(travel: Double) {
        guard isShown || isPending, !items.isEmpty else { return }
        lastTravel = travel
        let steps = Self.steps(travel: travel, step: settings.swipeStep)
        selection = min(max(swipeStart + steps, 0), items.count - 1)
    }

    func swipeEnded(cancelled: Bool) {
        if isPending {
            quickSwipeEnded(cancelled: cancelled)
            return
        }
        guard isShown else { return }
        DiagnosticsLog.append(
            "spaces", "switcher swipe: travel=\(String(format: "%.2f", lastTravel)) step=\(String(format: "%.2f", settings.swipeStep))"
        )
        finish(switching: !cancelled)
    }

    /// Lifted before the switcher showed: switch without it, to the chosen window or, with the
    /// option on, the previous app (spec AS-16).
    private func quickSwipeEnded(cancelled: Bool) {
        isPending = false
        showTimer?.invalidate()
        showTimer = nil
        DiagnosticsLog.append("spaces", "switcher quick swipe: travel=\(String(format: "%.2f", lastTravel)) cancelled=\(cancelled)")
        guard !cancelled else { return }
        let front = NSWorkspace.shared.frontmostApplication?.processIdentifier
        // The previous app among the listed (covered) windows first, not the one beside the front one;
        // from every window only when none is listed (spec AS-29).
        let target = settings.quickSwipeToPreviousApp
            ? Self.previousApp(items, front: front) ?? Self.previousApp(allWindows(front: front), front: front) : selected
        if let target {
            SwitcherWindows.activate(target)
        }
    }

    // MARK: - Keys (spec AS-8…AS-10)

    private func registerShortcut() {
        guard settings.shortcut != registered || (permanent.isEmpty && settings.shortcut != nil && settings.isOn) else { return }
        permanent.forEach { UnregisterEventHotKey($0) }
        permanent = []
        registered = settings.shortcut
        guard settings.isOn, let shortcut = settings.shortcut else { return }
        permanent += register(shortcut.keyCode, shortcut.modifiers, .open)
        permanent += register(shortcut.keyCode, shortcut.modifiers | UInt32(shiftKey), .back)
    }

    private func beginKeyboard() {
        heldModifiers = (settings.shortcut?.modifiers ?? 0) & UInt32(optionKey | cmdKey | controlKey)
        registerTemporary(modifiers: heldModifiers)
        let timer = Timer(timeInterval: 0.03, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.checkRelease() }
        }
        timer.tolerance = 0.006
        RunLoop.main.add(timer, forMode: .common)
        releaseTimer = timer
    }

    /// Letting go of the modifiers switches; with Hold the switcher stays for a click or Return.
    private func checkRelease() {
        let flags = CGEventSource.flagsState(.combinedSessionState)
        let held = flags.contains(.maskAlternate) || flags.contains(.maskCommand) || flags.contains(.maskControl)
        guard !held else { return }
        releaseTimer?.invalidate()
        releaseTimer = nil
        if settings.holdsAfterRelease {
            isHolding = true
            unregisterTemporary()
            registerTemporary(modifiers: 0)
        } else {
            finish(switching: true)
        }
    }

    private func fired(_ raw: UInt32) {
        guard let action = Action(rawValue: raw) else { return }
        switch action {
        case .open, .back:
            if isShown {
                move(by: action == .open ? 1 : -1)
            } else {
                open()
                if isShown {
                    if action == .back { selection = items.count - 1 }
                    beginKeyboard()
                }
            }
        case .left: move(by: -1)
        case .right: move(by: 1)
        case .cancel, .cancelPlain: finish(switching: false)
        case .confirm: finish(switching: true)
        case .close, .minimize, .quit, .hide: act(action)
        }
    }

    private func act(_ action: Action) {
        guard let item = selected else { return }
        switch action {
        case .close: SwitcherWindows.close(item)
        case .minimize: SwitcherWindows.minimize(item)
        case .quit: SwitcherWindows.quit(item)
        default: SwitcherWindows.hide(item)
        }
        items.removeAll { action == .quit || action == .hide ? $0.pid == item.pid : $0.id == item.id }
        if items.isEmpty { finish(switching: false) } else { selection = min(selection, items.count - 1) }
    }

    private func registerTemporary(modifiers: UInt32) {
        let keys: [(Int, Action)] = [
            (kVK_LeftArrow, .left), (kVK_RightArrow, .right), (kVK_UpArrow, .left), (kVK_DownArrow, .right),
            (kVK_Escape, .cancel), (kVK_ANSI_W, .close), (kVK_ANSI_M, .minimize), (kVK_ANSI_Q, .quit), (kVK_ANSI_H, .hide),
            (kVK_Return, .confirm)
        ]
        for (key, action) in keys { temporary += register(UInt32(key), modifiers, action) }
        if modifiers != 0 { temporary += register(UInt32(kVK_Escape), 0, .cancelPlain) }
    }

    private func unregisterTemporary() {
        temporary.forEach { UnregisterEventHotKey($0) }
        temporary = []
    }

    private func register(_ keyCode: UInt32, _ modifiers: UInt32, _ action: Action) -> [EventHotKeyRef] {
        var reference: EventHotKeyRef?
        let id = EventHotKeyID(signature: Self.signature, id: action.rawValue)
        let status = RegisterEventHotKey(keyCode, modifiers, id, GetApplicationEventTarget(), 0, &reference)
        guard status == noErr, let reference else {
            DiagnosticsLog.append("shortcuts", "switcher key \(action) not registered (\(status))")
            return []
        }
        return [reference]
    }

    private func installHandler() {
        guard handler == nil else { return }
        let callback: EventHandlerUPP = { _, event, userData in
            // Only the Wingmate the pointer is on acts (spec U-22).
            guard let event, let userData, DevPointer.ownsInput else { return OSStatus(eventNotHandledErr) }
            var hotKey = EventHotKeyID()
            let status = GetEventParameter(
                event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID), nil,
                MemoryLayout<EventHotKeyID>.size, nil, &hotKey
            )
            guard status == noErr, hotKey.signature == SwitcherController.signature else { return OSStatus(eventNotHandledErr) }
            let controller = Unmanaged<SwitcherController>.fromOpaque(userData).takeUnretainedValue()
            let raw = hotKey.id
            MainActor.assumeIsolated { controller.fired(raw) }
            return noErr
        }
        var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), callback, 1, &spec, Unmanaged.passUnretained(self).toOpaque(), &handler)
    }
}

extension SwitcherController {
    /// Every window, covered or not (spec AS-27).
    private func allWindows(front: pid_t?) -> [SwitcherItem] {
        var options = settings.windowOptions(display: settings.currentDisplayOnly ? displayFrame() : nil, focusedPID: front)
        options.onlyCovered = false
        return SwitcherWindows.list(options)
    }

    /// A slow listing goes into the log, to find what holds the switcher up (spec AS-23).
    private static func noteIfSlow(since start: Date) {
        let elapsed = Date().timeIntervalSince(start)
        if elapsed > 0.05 { DiagnosticsLog.append("spaces", "switcher list slow: \(Int(elapsed * 1000)) ms") }
    }

    nonisolated static func steps(travel: Double, step: Double) -> Int {
        let value = travel / max(step, 0.01)
        // 0.3 / 0.05 is 5.999…: a hair of tolerance keeps it 6.
        return Int((value + (value >= 0 ? 1e-9 : -1e-9)).rounded(.towardZero))
    }

    /// The most recently used window of another app than the front one.
    nonisolated static func previousApp(_ items: [SwitcherItem], front: pid_t?) -> SwitcherItem? {
        let front = front ?? items.first?.pid
        return items.first { $0.pid != front }
    }
}

// MARK: - Ready before the swipe (spec AS-24)

extension SwitcherController {
    /// The windows, the way back chosen and their last previews at once; fresh ones replace them
    /// as they come (spec AS-24).
    /// - Returns: true when no window was covered, so every window is listed.
    fileprivate func load() -> Bool {
        let front = NSWorkspace.shared.frontmostApplication?.processIdentifier
        var options = settings.windowOptions(display: settings.currentDisplayOnly ? displayFrame() : nil, focusedPID: front)
        items = SwitcherWindows.list(options)
        let listsAll = items.isEmpty && options.onlyCovered
        if listsAll {
            options.onlyCovered = false
            items = SwitcherWindows.list(options)
        }
        // Covered windows only: the front one is not listed, so the first is the way back (spec AS-14).
        selection = items.count > 1 && !options.onlyCovered && items[0].pid == front ? 1 : 0
        let ids = Set(items.map(\.id))
        previews = previewCache.filter { ids.contains($0.key) }
        return listsAll
    }

    /// Takes the windows' previews into the cache, and into the open switcher.
    fileprivate func capturePreviews(_ wanted: [SwitcherItem]) {
        Task { [weak self] in
            let captured = await SwitcherPreviews.capture(wanted)
            guard let self else { return }
            // New pictures never come in while the list drops down: that is what stuttered (spec AS-30).
            try? await Task.sleep(for: .seconds(max(0, 0.25 - Date().timeIntervalSince(self.shownAt))))
            self.previewCache.merge(captured) { $1 }
            if self.previewCache.count > 80 { self.previewCache = captured }
            if self.isShown { self.previews.merge(captured) { $1 } }
        }
    }

    /// The switcher's fingers landed: the window list and the previews get going before the
    /// swipe, so neither the quick switch nor the drop-down waits after a long idle time (spec AS-24).
    func warmUp() {
        guard settings.isOn, !isShown, !isPending, Date().timeIntervalSince(lastWarm) > 0.5 else { return }
        lastWarm = Date()
        // Into the unseen list in the notch too: it is drawn before it drops down (spec AS-30).
        _ = load()
        let listed = items
        AppIconCache.warm(listed.map(\.pid))
        // The likely targets wake while the fingers still move (spec AS-26).
        let front = NSWorkspace.shared.frontmostApplication?.processIdentifier
        let others = listed.map(\.pid).filter { $0 != front }
        AppWaker.wake(Array(others.prefix(2)) + [AppWaker.previous].compactMap { $0 })
        // Only the window list of the capture service, which takes no picture (no recording
        // indicator); it wakes the service so the previews come quickly (spec AS-24).
        if settings.showsPreviews, !listed.isEmpty { SwitcherPreviews.wake() }
    }
}
