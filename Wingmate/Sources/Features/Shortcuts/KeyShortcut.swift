import AppKit
import Carbon.HIToolbox
import Observation

/// A global keyboard shortcut (spec SC-1).
struct KeyShortcut: Codable, Equatable, Sendable {
    let keyCode: UInt32
    /// Carbon modifier bits (cmdKey, optionKey, controlKey, shiftKey).
    let modifiers: UInt32
    /// E.g. "⌥1".
    let display: String

    private static let namedKeys: [Int: String] = [
        kVK_Space: "Space", kVK_Return: "↩", kVK_Tab: "⇥", kVK_Escape: "⎋", kVK_Delete: "⌫",
        kVK_LeftArrow: "←", kVK_RightArrow: "→", kVK_UpArrow: "↑", kVK_DownArrow: "↓",
        kVK_F1: "F1", kVK_F2: "F2", kVK_F3: "F3", kVK_F4: "F4", kVK_F5: "F5", kVK_F6: "F6",
        kVK_F7: "F7", kVK_F8: "F8", kVK_F9: "F9", kVK_F10: "F10", kVK_F11: "F11", kVK_F12: "F12"
    ]

    /// Digits and letters by key position, so Option-1 is "1" and not the symbol it types.
    private static let positionKeys: [Int: String] = [
        kVK_ANSI_0: "0", kVK_ANSI_1: "1", kVK_ANSI_2: "2", kVK_ANSI_3: "3", kVK_ANSI_4: "4",
        kVK_ANSI_5: "5", kVK_ANSI_6: "6", kVK_ANSI_7: "7", kVK_ANSI_8: "8", kVK_ANSI_9: "9"
    ]

    /// A shortcut from a key press; nil without Command, Option or Control (a plain key would
    /// take that key away from every app).
    static func make(keyCode: UInt16, flags: NSEvent.ModifierFlags, characters: String?) -> KeyShortcut? {
        let flags = flags.intersection([.command, .option, .control, .shift])
        guard !flags.isDisjoint(with: [.command, .option, .control]) else { return nil }
        var carbon: UInt32 = 0
        var symbols = ""
        if flags.contains(.control) { carbon |= UInt32(controlKey); symbols += "⌃" }
        if flags.contains(.option) { carbon |= UInt32(optionKey); symbols += "⌥" }
        if flags.contains(.shift) { carbon |= UInt32(shiftKey); symbols += "⇧" }
        if flags.contains(.command) { carbon |= UInt32(cmdKey); symbols += "⌘" }
        let code = Int(keyCode)
        let typed = (characters ?? "").trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        let key = namedKeys[code] ?? positionKeys[code] ?? (typed.isEmpty ? "Key \(code)" : typed)
        return KeyShortcut(keyCode: UInt32(keyCode), modifiers: carbon, display: symbols + key)
    }
}

/// The features' shortcuts (spec SC-1, SC-2) and the Quick shortcuts chain (spec SC-10…SC-14),
/// persisted in UserDefaults.
@MainActor
@Observable
final class ShortcutStore {
    private static let shortcutsKey = "featureShortcuts"
    private static let pinKey = "shortcutPins"
    private static let pinShortcutKey = "pinShortcut"
    private static let pinnedKey = "shortcutPinnedFeatures"
    private static let quickAskKey = "aiQuickAskShortcutSet"
    /// v1.10.10's chains of module shortcuts (spec SC-14), read once to move them over.
    private static let pressOrderKey = "shortcutPressOrder"
    private static let quickOnKey = "quickShortcutsOn"
    private static let quickShortcutKey = "quickShortcut"
    private static let quickModulesKey = "quickShortcutModules"

    private(set) var shortcuts: [FeatureID: KeyShortcut] {
        didSet { save() }
    }

    /// The features whose shortcut also pins the panel, so it stays open (spec SC-2).
    private(set) var pinnedFeatures: Set<FeatureID> {
        didSet { defaults.set(pinnedFeatures.map(\.rawValue).sorted(), forKey: Self.pinnedKey) }
    }

    /// Quick shortcuts on or off (spec SC-10).
    private(set) var quickIsOn: Bool {
        didSet { defaults.set(quickIsOn, forKey: Self.quickOnKey) }
    }

    /// The Quick shortcuts combination, ⌃Space unless changed (spec SC-10).
    private(set) var quickShortcut: KeyShortcut {
        didSet { defaults.set(try? JSONEncoder().encode(quickShortcut), forKey: Self.quickShortcutKey) }
    }

    /// The modules ticked for Quick shortcuts, in press order (spec SC-11).
    var quickModules: [FeatureID] {
        didSet { defaults.set(quickModules.map(\.rawValue), forKey: Self.quickModulesKey) }
    }

    /// macOS or another app holds the combination: it could not be registered (spec SC-13).
    var quickIsTaken = false

    func pins(_ feature: FeatureID) -> Bool {
        pinnedFeatures.contains(feature)
    }

    /// Whether the module can be opened by a shortcut of its own or Quick shortcuts (spec SC-2, SC-12).
    func hasShortcut(_ feature: FeatureID) -> Bool {
        shortcuts[feature] != nil || (quickIsOn && quickModules.contains(feature))
    }

    /// Pinning only means something for a module that has a shortcut.
    func pinsWhenOpened(_ feature: FeatureID) -> Bool {
        hasShortcut(feature) && pins(feature)
    }

    func setPins(_ feature: FeatureID, _ pins: Bool) {
        if pins {
            pinnedFeatures.insert(feature)
        } else {
            pinnedFeatures.remove(feature)
        }
    }

    /// Pins the notch open, or releases it (spec SC-3).
    private(set) var pinShortcut: KeyShortcut? {
        didSet { defaults.set(pinShortcut.flatMap { try? JSONEncoder().encode($0) }, forKey: Self.pinShortcutKey) }
    }

    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        let stored = defaults.data(forKey: Self.shortcutsKey)
            .flatMap { try? JSONDecoder().decode([String: KeyShortcut].self, from: $0) } ?? [:]
        var loaded: [FeatureID: KeyShortcut] = [:]
        for (name, shortcut) in stored {
            if let feature = FeatureID(rawValue: name) { loaded[feature] = shortcut }
        }
        shortcuts = loaded
        if let stored = defaults.stringArray(forKey: Self.pinnedKey) {
            pinnedFeatures = Set(stored.compactMap(FeatureID.init(rawValue:)))
        } else {
            // Before 0.26 one switch pinned every feature.
            pinnedFeatures = defaults.bool(forKey: Self.pinKey) ? Set(FeatureID.allCases) : []
        }
        pinShortcut = defaults.data(forKey: Self.pinShortcutKey).flatMap { try? JSONDecoder().decode(KeyShortcut.self, from: $0) }
        quickIsOn = defaults.bool(forKey: Self.quickOnKey)
        quickShortcut = defaults.data(forKey: Self.quickShortcutKey)
            .flatMap { try? JSONDecoder().decode(KeyShortcut.self, from: $0) } ?? .controlSpace
        quickModules = (defaults.stringArray(forKey: Self.quickModulesKey) ?? []).compactMap(FeatureID.init(rawValue:))
        migrateChains()
        // A quick question from anywhere (spec AI-4): ⌃⌥A, once, if the module has no shortcut.
        if !defaults.bool(forKey: Self.quickAskKey) {
            defaults.set(true, forKey: Self.quickAskKey)
            if shortcuts[.claudeChat] == nil {
                shortcuts[.claudeChat] = .controlOptionA
            }
        }
        // didSet does not run in init.
        save()
    }

    /// v1.10.10's first chain becomes Quick shortcuts; other chains keep their first module (spec SC-14).
    private func migrateChains() {
        guard let raw = defaults.dictionary(forKey: Self.pressOrderKey) as? [String: Int] else { return }
        defaults.removeObject(forKey: Self.pressOrderKey)
        var order: [FeatureID: Int] = [:]
        for (name, value) in raw {
            if let feature = FeatureID(rawValue: name) { order[feature] = value }
        }
        var movedFirst = false
        for chain in Self.oldChains(shortcuts, order: order) {
            if !movedFirst, defaults.object(forKey: Self.quickOnKey) == nil {
                movedFirst = true
                quickShortcut = shortcut(chain[0])
                quickModules = chain
                quickIsOn = true
                defaults.set(true, forKey: Self.quickOnKey)
                defaults.set(chain.map(\.rawValue), forKey: Self.quickModulesKey)
                defaults.set(try? JSONEncoder().encode(quickShortcut), forKey: Self.quickShortcutKey)
                for feature in chain { shortcuts[feature] = nil }
            } else {
                for feature in chain.dropFirst() { shortcuts[feature] = nil }
            }
        }
    }

    private func shortcut(_ feature: FeatureID) -> KeyShortcut {
        shortcuts[feature] ?? .controlSpace
    }

    /// The combinations several modules shared in v1.10.10, each in press order (spec SC-14).
    private static func oldChains(_ shortcuts: [FeatureID: KeyShortcut], order: [FeatureID: Int]) -> [[FeatureID]] {
        let cases = FeatureID.allCases
        var seen: [KeyShortcut] = []
        for feature in cases {
            if let shortcut = shortcuts[feature], !seen.contains(where: { same($0, shortcut) }) { seen.append(shortcut) }
        }
        return seen.map { shortcut in
            shortcuts.filter { same($0.value, shortcut) }.map(\.key).sorted { lhs, rhs in
                let left = order[lhs] ?? Int.max, right = order[rhs] ?? Int.max
                if left != right { return left < right }
                return (cases.firstIndex(of: lhs) ?? 0) < (cases.firstIndex(of: rhs) ?? 0)
            }
        }
        .filter { $0.count > 1 }
    }

    static func same(_ lhs: KeyShortcut, _ rhs: KeyShortcut) -> Bool {
        lhs.keyCode == rhs.keyCode && lhs.modifiers == rhs.modifiers
    }

    /// Who else uses the combination, by name: modules, the pin key, Quick shortcuts (spec SC-8, SC-13).
    func users(of shortcut: KeyShortcut, besides feature: FeatureID? = nil, countingQuick: Bool = true) -> [String] {
        var names = FeatureID.allCases.filter { $0 != feature && shortcuts[$0].map { Self.same($0, shortcut) } ?? false }
            .map(\.title)
        if let pinShortcut, Self.same(pinShortcut, shortcut) { names.append("Pin the notch") }
        if countingQuick, quickIsOn, Self.same(quickShortcut, shortcut) { names.append("Quick shortcuts") }
        return names
    }

    func setPinShortcut(_ shortcut: KeyShortcut?) {
        if let shortcut {
            shortcuts = shortcuts.filter { !Self.same($0.value, shortcut) }
            if quickIsOn, Self.same(quickShortcut, shortcut) { quickIsOn = false }
        }
        pinShortcut = shortcut
    }

    /// Sets or clears a feature's shortcut; it takes the combination from whatever had it (spec SC-1, SC-8).
    func set(_ shortcut: KeyShortcut?, for feature: FeatureID) {
        var updated = shortcuts
        if let shortcut {
            updated = updated.filter { $0.key == feature || !Self.same($0.value, shortcut) }
            if let pinShortcut, Self.same(pinShortcut, shortcut) { self.pinShortcut = nil }
            if quickIsOn, Self.same(quickShortcut, shortcut) { quickIsOn = false }
        }
        updated[feature] = shortcut
        shortcuts = updated
    }

    /// Turns Quick shortcuts on, taking the combination from the others, or off (spec SC-10, SC-13).
    func setQuickOn(_ isOn: Bool) {
        if isOn { takeFromOthers(quickShortcut) }
        quickIsOn = isOn
    }

    /// A new Quick shortcuts combination; taken from the others while on (spec SC-13).
    func setQuickShortcut(_ shortcut: KeyShortcut) {
        if quickIsOn { takeFromOthers(shortcut) }
        quickIsTaken = false
        quickShortcut = shortcut
    }

    private func takeFromOthers(_ shortcut: KeyShortcut) {
        shortcuts = shortcuts.filter { !Self.same($0.value, shortcut) }
        if let pinShortcut, Self.same(pinShortcut, shortcut) { self.pinShortcut = nil }
    }

    /// Ticks a module for Quick shortcuts (at the end) or unticks it (spec SC-11).
    func setQuick(_ feature: FeatureID, _ isIn: Bool) {
        if isIn {
            if !quickModules.contains(feature) { quickModules.append(feature) }
        } else {
            quickModules.removeAll { $0 == feature }
        }
    }

    /// Each module combination with its module, for registering (spec SC-1).
    var chains: [(shortcut: KeyShortcut, features: [FeatureID])] {
        FeatureID.allCases.compactMap { feature in shortcuts[feature].map { ($0, [feature]) } }
    }

    private func save() {
        let named = Dictionary(uniqueKeysWithValues: shortcuts.map { ($0.key.rawValue, $0.value) })
        if let data = try? JSONEncoder().encode(named) { defaults.set(data, forKey: Self.shortcutsKey) }
    }
}

extension KeyShortcut {
    /// "1st", "2nd"… for a press in the Quick shortcuts chain (spec SC-11).
    static func ordinal(_ number: Int) -> String {
        let suffix = switch (number % 10, number % 100) {
        case (1, let teen) where teen != 11: "st"
        case (2, let teen) where teen != 12: "nd"
        case (3, let teen) where teen != 13: "rd"
        default: "th"
        }
        return "\(number)\(suffix)"
    }

    /// Whether every modifier of `modifiers` (Carbon bits) is still held (spec SH-1, SC-5).
    static func modifiersHeld(_ modifiers: UInt32) -> Bool {
        let flags = CGEventSource.flagsState(.combinedSessionState)
        if modifiers & UInt32(controlKey) != 0, !flags.contains(.maskControl) { return false }
        if modifiers & UInt32(shiftKey) != 0, !flags.contains(.maskShift) { return false }
        if modifiers & UInt32(optionKey) != 0, !flags.contains(.maskAlternate) { return false }
        if modifiers & UInt32(cmdKey) != 0, !flags.contains(.maskCommand) { return false }
        return true
    }

    /// ⌃Space: Quick shortcuts' combination until changed (spec SC-10).
    static let controlSpace = KeyShortcut(keyCode: UInt32(kVK_Space), modifiers: UInt32(controlKey), display: "⌃Space")

    /// ⌃⌥A: the AI module's quick question (spec AI-4).
    static let controlOptionA = KeyShortcut(keyCode: 0, modifiers: 0x1000 | 0x0800, display: "⌃⌥A")
}
