import Foundation

extension WhatsNew {
    /// The public 1.81.0 release (spec WN-4).
    static let publicSections1810: [WhatsNewSection] = [
        WhatsNewSection(title: "Notch", symbol: "hand.draw", items: [
            WhatsNewItem(symbol: "arrow.up", title: "Flick away one after another",
                         text: "Swipe up on a meeting's countdown and the next one is there to swipe away, without leaving the notch.")
        ])
    ]

    /// The public 1.80.0 release (spec WN-4).
    static let publicSections1800: [WhatsNewSection] = [
        WhatsNewSection(title: "Privacy", symbol: "lock.shield", items: [
            WhatsNewItem(symbol: "doc.text.magnifyingglass", title: "Cleaner diagnostics",
                         text: "Copy Diagnostics leaves out window titles from calls and every e-mail address."),
            WhatsNewItem(symbol: "internaldrive", title: "Nothing left in the cache",
                         text: "Replies from the network stay in memory; the old cache on disk is deleted."),
            WhatsNewItem(symbol: "square.and.arrow.up", title: "Less in the settings file",
                         text: "Export Settings leaves out personal lists unless you ask for them, and mail accounts always."),
            WhatsNewItem(symbol: "location", title: "Every permission in one place",
                         text: "Settings › Permissions also lists Microphone and Location.")
        ])
    ]
}
