import Foundation

extension WhatsNew {
    /// The 1.40 line onwards, newest first: kept here so the main list stays short.
    static let publicReleases140: [WhatsNewRelease] = [
        WhatsNewRelease(version: "1.41.0", sections: publicSections1410),
        WhatsNewRelease(version: "1.40.0", sections: publicSections1400)
    ]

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

    /// The public 1.41.0 release (spec WN-4).
    static let publicSections1410: [WhatsNewSection] = [
        WhatsNewSection(title: "Changes", symbol: "paintbrush", items: [
            WhatsNewItem(symbol: "circle.dotted", title: "Dotted session line",
                         text: "The AI usage and the sessions beside the notch are joined by a grey dotted line.")
        ]),
        WhatsNewSection(title: "Fixes", symbol: "wrench.and.screwdriver", items: [
            WhatsNewItem(symbol: "lock", title: "Uninstall with a password",
                         text: "The Cleaner removes apps that need your password; the notch stays open meanwhile.")
        ])
    ]
}
