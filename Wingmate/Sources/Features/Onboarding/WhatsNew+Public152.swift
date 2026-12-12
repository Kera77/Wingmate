import Foundation

extension WhatsNew {
    /// The public 1.52.0 release (spec WN-4).
    static let publicSections1520: [WhatsNewSection] = [
        WhatsNewSection(title: "Fixes", symbol: "wrench.and.screwdriver", items: [
            WhatsNewItem(symbol: "arrow.down.circle", title: "Google Chat app version",
                         text: "After you update the Google Chat app, Settings › Chats shows its new version at once.")
        ])
    ]
}
