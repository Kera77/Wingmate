import AppKit
import Carbon.HIToolbox

/// Registers the features' shortcuts system-wide (spec SC-1) and, beside them, the Quick shortcuts
/// combination with its modules in press order (spec SC-10…SC-12). Carbon hot keys need no permission.
@MainActor
final class HotkeyCenter {
    static let signature: OSType = 0x4459_4E43 // "DYNC"

    private let store: ShortcutStore
    private let onFire: ([FeatureID], KeyShortcut) -> Void
    private let onPin: () -> Void
    /// Esc while a chain is being stepped through (spec SC-5).
    var onEscape: () -> Void = {}
    private static let pinNumber = 100
    private static let quickNumber = 300
    private static let escapeNumbers: Set<Int> = [200, 201]
    private var references: [EventHotKeyRef] = []
    private var escapeReferences: [EventHotKeyRef] = []
    private var chainsByNumber: [Int: (shortcut: KeyShortcut, features: [FeatureID])] = [:]
    private var handler: EventHandlerRef?
    private var observer: ChangeObservation?

    init(store: ShortcutStore, onFire: @escaping ([FeatureID], KeyShortcut) -> Void, onPin: @escaping () -> Void) {
        self.store = store
        self.onFire = onFire
        self.onPin = onPin
    }

    func start() {
        installHandler()
        // Registers from the new state on the next run loop turn.
        observer = observeChanges { [store] in
            _ = store.shortcuts
            _ = store.pinShortcut
            _ = store.quickIsOn
            _ = store.quickShortcut
            _ = store.quickModules
        } onChange: { [weak self] in
            self?.register()
        }
        register()
    }

    private func installHandler() {
        guard handler == nil else { return }
        let callback: EventHandlerUPP = { _, event, userData in
            guard let event, let userData else { return OSStatus(eventNotHandledErr) }
            // Only the Wingmate the pointer is on acts (spec U-22).
            guard DevPointer.ownsInput else { return noErr }
            var hotKey = EventHotKeyID()
            let status = GetEventParameter(
                event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID), nil,
                MemoryLayout<EventHotKeyID>.size, nil, &hotKey
            )
            guard status == noErr else { return status }
            // The clipboard's keys have a handler of their own (spec CB-2).
            guard hotKey.signature == HotkeyCenter.signature else { return OSStatus(eventNotHandledErr) }
            let center = Unmanaged<HotkeyCenter>.fromOpaque(userData).takeUnretainedValue()
            let number = Int(hotKey.id)
            MainActor.assumeIsolated { center.fired(number) }
            return noErr
        }
        var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(
            GetApplicationEventTarget(), callback, 1, &spec, Unmanaged.passUnretained(self).toOpaque(), &handler
        )
    }

    private var registered: [Int: KeyShortcut] = [:]

    private func register() {
        var wanted: [Int: KeyShortcut] = [:]
        var chains: [Int: (shortcut: KeyShortcut, features: [FeatureID])] = [:]
        for (index, chain) in store.chains.enumerated() {
            wanted[index + 1] = chain.shortcut
            chains[index + 1] = chain
        }
        if let pin = store.pinShortcut { wanted[Self.pinNumber] = pin }
        // Nothing ticked: the combination stays free for other apps (spec SC-10).
        if store.quickIsOn, !store.quickModules.isEmpty {
            wanted[Self.quickNumber] = store.quickShortcut
            chains[Self.quickNumber] = (store.quickShortcut, store.quickModules)
        }
        chainsByNumber = chains
        if wanted[Self.quickNumber] == nil { store.quickIsTaken = false }
        guard wanted != registered else { return }
        registered = wanted

        references.forEach { UnregisterEventHotKey($0) }
        references = []
        for (number, shortcut) in wanted {
            var reference: EventHotKeyRef?
            let id = EventHotKeyID(signature: Self.signature, id: UInt32(number))
            let status = RegisterEventHotKey(shortcut.keyCode, shortcut.modifiers, id, GetApplicationEventTarget(), 0, &reference)
            if number == Self.quickNumber { store.quickIsTaken = status != noErr }
            if status == noErr, let reference {
                references.append(reference)
            } else {
                DiagnosticsLog.append("shortcuts", "#\(number) \(shortcut.display) not registered (\(status))")
            }
        }
    }

    private func fired(_ number: Int) {
        if number == Self.pinNumber {
            onPin()
            return
        }
        if Self.escapeNumbers.contains(number) {
            onEscape()
            return
        }
        guard let chain = chainsByNumber[number] else { return }
        onFire(chain.features, chain.shortcut)
    }

    /// Esc, with and without the chain's modifiers, belongs to Wingmate while choosing (spec SC-5).
    func setEscape(_ isOn: Bool, modifiers: UInt32) {
        escapeReferences.forEach { UnregisterEventHotKey($0) }
        escapeReferences = []
        guard isOn else { return }
        for (number, mods) in [(200, modifiers), (201, UInt32(0))] {
            var reference: EventHotKeyRef?
            let id = EventHotKeyID(signature: Self.signature, id: UInt32(number))
            if RegisterEventHotKey(UInt32(kVK_Escape), mods, id, GetApplicationEventTarget(), 0, &reference) == noErr,
               let reference {
                escapeReferences.append(reference)
            }
        }
    }
}
