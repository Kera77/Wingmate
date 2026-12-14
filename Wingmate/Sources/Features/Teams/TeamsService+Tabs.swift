import Foundation

// MARK: - Teams in a background tab (spec MT-13)

extension TeamsService {
    /// Teams not readable: a Teams tab behind another one in the default browser says why.
    func findBackgroundTab() async {
        // Ardia lists the same tab in each of its windows: active in one, it is not in the background (spec MT-22).
        let tabs = await TeamsTabs.read() ?? []
        let tab = tabs.contains(where: \.isActive) ? nil : tabs.first
        guard isEnabled, snapshot == nil else { return }
        backgroundTab = tab
        if tab != nil { setState(.backgroundTab) }
    }

    /// Settings' button: the tab moves to a window of its own, where Teams can be read.
    func moveToOwnWindow() {
        guard let tab = backgroundTab else { return }
        Task {
            let moved = await TeamsTabs.moveToOwnWindow(tab)
            TeamsLog.write(moved ? "moved to its own window" : "move failed")
            backgroundTab = nil
            try? await Task.sleep(for: .seconds(3))
            refresh()
        }
    }
}
