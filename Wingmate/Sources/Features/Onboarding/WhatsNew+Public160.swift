import Foundation

extension WhatsNew {
    /// The public 1.60.0 release (spec WN-4).
    static let publicSections1600: [WhatsNewSection] = [
        WhatsNewSection(title: "Fixes", symbol: "wrench.and.screwdriver", items: [
            WhatsNewItem(symbol: "bubble.left.and.bubble.right", title: "Teams works again",
                         text: "Chats and notifications from the newest Teams app show again, also behind other windows.")
        ])
    ]
}
