import AppKit

/// Steps through the modules that share a shortcut while its modifiers are held (spec SC-5…SC-7).
/// On the closed notch a bar shows the chosen module and letting go opens it; on a panel showing
/// another module the panel itself switches at each press.
@MainActor
final class ModuleChainCycler {
    /// The bar pops up only if the modifiers stay down this long (spec SC-5, like SH-14).
    static let barDelay: TimeInterval = 0.15

    private let store: ShortcutStore
    private let target: () -> NotchController?
    /// Registers Esc (true, with the modifiers) or lets it go (spec SC-5).
    var setEscape: (Bool, UInt32) -> Void = { _, _ in }

    private struct Choosing {
        let shortcut: KeyShortcut
        let modules: [FeatureID]
        var index: Int
        weak var controller: NotchController?
        /// The panel was open on another module: it switches at once.
        let live: Bool
        let wasPinned: Bool
    }

    private var choosing: Choosing?
    private var releaseTimer: Timer?
    private var barTimer: Timer?

    init(store: ShortcutStore, target: @escaping () -> NotchController?) {
        self.store = store
        self.target = target
    }

    /// The next press after `index` among `count`, round and round (spec SC-5).
    nonisolated static func next(after index: Int, count: Int) -> Int {
        count > 0 ? (index + 1) % count : 0
    }

    func pressed(_ chain: [FeatureID], shortcut: KeyShortcut) {
        if var current = choosing, ShortcutStore.same(current.shortcut, shortcut) {
            current.index = Self.next(after: current.index, count: current.modules.count)
            choosing = current
            step(current, showBar: true)
            return
        }
        end()
        guard let controller = target() else { return }
        let modules = chain.filter { controller.settings.isEnabled($0) }
        guard modules.count > 1 else {
            // One module: just as before (spec SC-6).
            if let only = modules.first { controller.toggle(only, pinned: store.pinsWhenOpened(only)) }
            return
        }
        guard !controller.callIsShown else { return }
        if let shown = modules.first(where: controller.isShowing) {
            // A module of the chain is open: the shortcut closes it, as SC-1 (spec SC-6).
            controller.toggle(shown, pinned: store.pinsWhenOpened(shown))
            return
        }
        let live = controller.model.isExpanded && !controller.model.isPreview
        let started = Choosing(
            shortcut: shortcut, modules: modules, index: 0, controller: controller,
            live: live, wasPinned: controller.model.isPinned
        )
        choosing = started
        watchRelease(started.shortcut.modifiers)
        if live {
            step(started, showBar: false)
        } else {
            showBarLater()
        }
    }

    private func step(_ current: Choosing, showBar: Bool) {
        guard let controller = current.controller else { return end() }
        let module = current.modules[current.index]
        if current.live {
            let pins = store.pinsWhenOpened(module)
            controller.open(module, pinned: pins)
            // A pinning module before this one must not leave the panel pinned (spec SC-7).
            if !pins { controller.model.isPinned = current.wasPinned }
        } else if showBar || controller.model.moduleChoice != nil {
            barTimer?.invalidate()
            barTimer = nil
            controller.model.moduleChoice = ModuleChoice(modules: current.modules, chosen: module)
        }
    }

    private func showBarLater() {
        let timer = Timer(timeInterval: Self.barDelay, repeats: false) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self, let current = self.choosing else { return }
                self.step(current, showBar: true)
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        barTimer = timer
    }

    private func watchRelease(_ modifiers: UInt32) {
        setEscape(true, modifiers)
        let timer = Timer(timeInterval: 0.03, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                guard !KeyShortcut.modifiersHeld(modifiers) else { return }
                self?.released()
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        releaseTimer = timer
    }

    private func released() {
        guard let current = choosing else { return end() }
        end()
        guard !current.live, let controller = current.controller else { return }
        let module = current.modules[current.index]
        controller.open(module, pinned: store.pinsWhenOpened(module))
    }

    /// Esc: nothing opens (spec SC-5).
    func cancel() {
        end()
    }

    private func end() {
        releaseTimer?.invalidate()
        releaseTimer = nil
        barTimer?.invalidate()
        barTimer = nil
        if choosing != nil { setEscape(false, 0) }
        choosing?.controller?.model.moduleChoice = nil
        choosing = nil
    }
}

extension HotkeyCenter {
    /// The modules' shortcuts with their chains (spec SC-1, SC-5), started.
    static func startModules(store: ShortcutStore, manager: NotchManager) -> HotkeyCenter {
        let cycler = ModuleChainCycler(store: store) { [weak manager] in manager?.controllerUnderPointer() }
        let center = HotkeyCenter(
            store: store,
            onFire: { cycler.pressed($0, shortcut: $1) },
            onPin: { [weak manager] in manager?.togglePin() }
        )
        cycler.setEscape = { [weak center] in center?.setEscape($0, modifiers: $1) }
        center.onEscape = { cycler.cancel() }
        center.start()
        return center
    }
}

/// The chain's modules under the closed notch while the shortcut is held (spec SC-5).
struct ModuleChoice: Equatable {
    let modules: [FeatureID]
    let chosen: FeatureID
}
