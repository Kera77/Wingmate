import Foundation

extension WhatsNew {
    /// The public 1.40.0 release (spec WN-4).
    static let publicSections1400: [WhatsNewSection] = [
        WhatsNewSection(title: "New", symbol: "sparkles", items: [
            WhatsNewItem(symbol: "hand.draw", title: "Swipe in a direction, open a module",
                         text: "Set a module for each swipe direction in Settings › Modules; lift your fingers to open it."),
            WhatsNewItem(symbol: "rectangle.roundedtop", title: "Round corners on wide modules",
                         text: "A module wider than the top row gets round top corners.")
        ]),
        WhatsNewSection(title: "Fixes", symbol: "wrench.and.screwdriver", items: [
            WhatsNewItem(symbol: "tray.full", title: "Smoother large Tray",
                         text: "The Tray's large view opens smoothly.")
        ])
    ]
}
