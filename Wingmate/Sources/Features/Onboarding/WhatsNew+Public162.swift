import Foundation

extension WhatsNew {
    /// The public 1.62.0 release (spec WN-4).
    static let publicSections1620: [WhatsNewSection] = [
        WhatsNewSection(title: "Menu bar", symbol: "menubar.rectangle", items: [
            WhatsNewItem(symbol: "drop.halffull", title: "Glass in the menu bar's color",
                         text: "With a colored menu bar, the notch's glass can take its color instead of the accent.",
                         settings: .appearance),
            WhatsNewItem(symbol: "arrow.left.and.right", title: "Gradient follows the notch",
                         text: "A Center gradient can keep its middle color as wide as the notch, the outer colors rising from its edges.",
                         settings: .menuBar)
        ]),
        WhatsNewSection(title: "Changes", symbol: "paintbrush", items: [
            WhatsNewItem(symbol: "cursorarrow.rays", title: "Calmer hover",
                         text: "Only the still icons beside the notch grow under the pointer; countdowns and AI rings just brighten."),
            WhatsNewItem(symbol: "gearshape", title: "Straight to new settings",
                         text: "A line about a new setting in What's new has a button that opens it.")
        ]),
        WhatsNewSection(title: "Fixes", symbol: "wrench.and.screwdriver", items: [
            WhatsNewItem(symbol: "hand.draw", title: "Quick first swipes",
                         text: "The first three-finger swipe up and the first swipe down on the notch open at once, also after a pause."),
            WhatsNewItem(symbol: "ipad.landscape", title: "Steady menus",
                         text: "The iPad and other button menus no longer slide down a row when the pointer reaches them.")
        ])
    ]
}
