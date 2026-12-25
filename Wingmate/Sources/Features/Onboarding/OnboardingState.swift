import Foundation

/// The steps of the first-launch tour, in order (spec OB-14…OB-22).
enum OnboardingStep: Int, CaseIterable, Sendable {
    case welcome
    case openClose
    case moving
    case modules
    case beside
    case power
    case look
    case permissions
    case ready

}

/// Quick tour or Full setup, picked on the Welcome step (spec OB-39).
enum OnboardingMode: String, Sendable {
    case quick
    case full
}

/// One page of the tour: a tour step, a module's setup or a settings page (spec OB-40…OB-42).
enum OnboardingPage: Hashable, Sendable {
    case step(OnboardingStep)
    case module(FeatureID)
    case settings(SettingsTab)

    /// The pages in order; the same count whatever is switched on (spec OB-43).
    static func list(_ mode: OnboardingMode, hasSwitcher: Bool = true) -> [OnboardingPage] {
        guard mode == .full else { return OnboardingStep.allCases.map(Self.step) }
        let tabs: [SettingsTab] = [.features, .general, .appearance, .focus, .switcher, .screenshots, .automations, .menuBar]
        return [OnboardingStep.welcome, .openClose, .moving].map(Self.step)
            + OnboardingModulesStep.groups.flatMap(\.1).map(Self.module)
            + [OnboardingStep.beside, .power].map(Self.step)
            + tabs.filter { hasSwitcher || $0 != .switcher }.map(Self.settings)
            + [OnboardingStep.permissions, .ready].map(Self.step)
    }
}

/// Where the tour stands, kept in UserDefaults (spec OB-1, OB-4, OB-23, OB-28).
struct OnboardingProgress {
    static let completedKey = "onboarding.completed"
    static let stepKey = "onboarding.step"
    static let modeKey = "onboarding.mode"
    /// A new list for the rewritten tips, so they show once after the update (spec OB-37).
    static let seenTipsKey = "onboarding.seenTips2"
    static let tipsOffKey = "onboarding.tipsOff"

    let defaults: UserDefaults

    var isCompleted: Bool { defaults.bool(forKey: Self.completedKey) }

    /// The page a tour left half way starts again from, in its mode (spec OB-4, OB-39).
    var savedIndex: Int { defaults.integer(forKey: Self.stepKey) }
    var savedMode: OnboardingMode { OnboardingMode(rawValue: defaults.string(forKey: Self.modeKey) ?? "") ?? .quick }

    func save(_ index: Int, mode: OnboardingMode) {
        defaults.set(index, forKey: Self.stepKey)
        defaults.set(mode.rawValue, forKey: Self.modeKey)
    }

    /// Done or skipped: it does not come back by itself (spec OB-3).
    func complete() {
        defaults.set(true, forKey: Self.completedKey)
        defaults.removeObject(forKey: Self.stepKey)
        defaults.removeObject(forKey: Self.modeKey)
    }

    /// Replay tour: the tour and the first-use tips start over (spec OB-5, OB-28).
    func reset() {
        defaults.removeObject(forKey: Self.completedKey)
        defaults.removeObject(forKey: Self.stepKey)
        defaults.removeObject(forKey: Self.modeKey)
        defaults.removeObject(forKey: Self.seenTipsKey)
        defaults.removeObject(forKey: Self.tipsOffKey)
    }

    /// End tour: done, and no first-use tips any more (spec OB-32).
    func end() {
        complete()
        defaults.set(true, forKey: Self.tipsOffKey)
    }

    var tipsOff: Bool { defaults.bool(forKey: Self.tipsOffKey) }

    /// Something End tour would stop: the tour itself, or tips still to come (spec OB-32).
    func canEnd(running: Bool) -> Bool {
        running || !isCompleted || !tipsOff
    }

    var seenTips: Set<String> {
        Set(defaults.stringArray(forKey: Self.seenTipsKey) ?? [])
    }

    func markTipSeen(_ tip: String) {
        defaults.set((seenTips.union([tip])).sorted(), forKey: Self.seenTipsKey)
    }

    /// The tip to show when a module or one of its tabs opens, marked as seen: its own the first
    /// time, then once the resize tip on the second one opened (spec OB-26, OB-27, OB-37).
    func takeTip(for feature: FeatureID, tab: String? = nil) -> FirstUseTip? {
        guard isCompleted, !tipsOff else { return nil }
        let seen = seenTips
        let id = OnboardingTips.id(for: feature, tab: tab)
        let text = OnboardingTips.text(forID: id)
        if !seen.contains(id), !text.isEmpty {
            markTipSeen(id)
            return FirstUseTip(id: id, text: text)
        }
        let modulesSeen = seen.subtracting([OnboardingTips.resizeID]).count
        guard modulesSeen >= 2, !seen.contains(OnboardingTips.resizeID) else { return nil }
        markTipSeen(OnboardingTips.resizeID)
        return FirstUseTip(id: OnboardingTips.resizeID, text: OnboardingTips.resizeText)
    }
}

/// One line shown at the bottom of a module the first time it opens (spec OB-26).
struct FirstUseTip: Equatable, Sendable {
    let id: String
    let text: String
}
