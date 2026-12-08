import Foundation

extension NotchViewModel {
    func step(_ direction: NavigationDirection) {
        step(by: direction == .next ? 1 : -1)
    }

    /// The current module is the last (`.next`) or the first (`.previous`) one (spec M-13).
    func isAtEnd(_ direction: NavigationDirection) -> Bool {
        let features = settings.listedFeatures
        guard let index = features.firstIndex(of: settings.hostFeature(of: currentFeature)) else { return true }
        return direction == .next ? index == features.count - 1 : index == 0
    }
}

extension NotchViewModel {
    /// A merged module's tab picked by hand: shown now and on every opening until the next pick (spec MG-10).
    func pickTab(_ tab: FeatureID) {
        settings.chooseTab(tab, of: settings.hostFeature(of: tab))
        select(tab, exact: true)
    }

    /// More than one page away from the current module (spec S-8); a tab of the same module is not.
    func isJump(to feature: FeatureID) -> Bool {
        let host = settings.hostFeature(of: currentFeature)
        // Back to the host from its tab (Weather → Calendar) slides like any tab (spec D-29, D-50).
        guard settings.hostFeature(of: feature) != host else { return false }
        let pages = NotchView.pages(listed: settings.listedFeatures, current: currentFeature, host: host)
        guard let start = pages.firstIndex(of: currentFeature),
              let target = pages.firstIndex(of: feature) ?? pages.firstIndex(of: settings.hostFeature(of: feature))
        else { return true }
        return abs(target - start) > 1
    }
}
