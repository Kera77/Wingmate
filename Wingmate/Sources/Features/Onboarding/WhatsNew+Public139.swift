import Foundation

extension WhatsNew {
    /// 1.39.0: the Tray's folder browser, sessions only on hover, swiping sessions away in a row (spec WN-4).
    static let publicSections1390: [WhatsNewSection] = [
        WhatsNewSection(title: "New", symbol: "sparkles", items: [
            WhatsNewItem(symbol: "arrow.up.left.and.arrow.down.right", title: "Browse folders in the Tray",
                         text: "The Tray's enlarge button opens a small Finder: favourites, back and forward, search and sorting.")
        ]),
        WhatsNewSection(title: "Fixes", symbol: "wrench.and.screwdriver", items: [
            WhatsNewItem(symbol: "hand.point.up", title: "Sessions only on hover",
                         text: "A new Claude Code session no longer drops the sessions down by itself."),
            WhatsNewItem(symbol: "arrow.up", title: "Swipe sessions away in a row",
                         text: "After swiping one session away, the next drops down at once, ready to swipe.")
        ])
    ]
}
