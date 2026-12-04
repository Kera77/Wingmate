import Foundation

extension WhatsNew {
    /// The test builds after 1.23.0, newest first; merged into one entry at the next public release (spec WN-4).
    static let testBuilds112: [WhatsNewRelease] = [
        WhatsNewRelease(version: "1.23.1", items: [
            WhatsNewItem(symbol: "phone.fill", title: "Calls beside the notch",
                         text: "The caller is on the left of the notch, the three buttons are on the right."),
            WhatsNewItem(symbol: "apple.terminal", title: "Terminal types at once",
                         text: "No click needed, and it closes like every other module or with a swipe up."),
            WhatsNewItem(symbol: "sun.max.fill", title: "Brightness on the trackpad",
                         text: "The right edge sets the brightness also after Wingmate started with the lid closed."),
            WhatsNewItem(symbol: "bubble.left.fill", title: "Google Chat goes back to Home",
                         text: "After you read a message in the notch, new ones in that chat still show as unread."),
            WhatsNewItem(symbol: "envelope.fill", title: "Mail without Gmail",
                         text: "Mail's badge leaves Gmail's messages to Gmail's own badge.")
        ])
    ]
}
