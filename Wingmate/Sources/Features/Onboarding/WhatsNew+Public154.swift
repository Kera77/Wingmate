import Foundation

extension WhatsNew {
    /// The public 1.54.0 release (spec WN-4).
    static let publicSections1540: [WhatsNewSection] = [
        WhatsNewSection(title: "New", symbol: "star", items: [
            WhatsNewItem(symbol: "chevron.down", title: "Lists fold",
                         text: "Click Favorites, Notes, Locations or another title in a module's list to fold that part; it stays so.")
        ]),
        WhatsNewSection(title: "Fixes", symbol: "wrench.and.screwdriver", items: [
            WhatsNewItem(symbol: "hare", title: "Smoother notch",
                         text: "Opening Notes and scrolling its list no longer stutter after a new message."),
            WhatsNewItem(symbol: "keyboard", title: "The keyboard follows the mouse off the notch",
                         text: "With Notes open, the window you point at gets the keys; back on the notch, you type on."),
            WhatsNewItem(symbol: "star.fill", title: "Favorite notes in both places",
                         text: "A favorite no longer leaves an empty row in its folder's list.")
        ])
    ]
}
