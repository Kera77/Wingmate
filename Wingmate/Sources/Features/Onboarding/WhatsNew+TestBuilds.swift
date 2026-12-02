import Foundation

extension WhatsNew {
    /// The test builds after 1.20.0, newest first; merged into one entry at the next public release (spec WN-4).
    static let testBuilds112: [WhatsNewRelease] = [
        WhatsNewRelease(version: "1.20.1", items: [
            WhatsNewItem(symbol: "shippingbox", title: "Deploys at the session",
                         text: "A Claude Code session that deploys shows each step and the GitHub build in its row.")
        ])
    ]
}
