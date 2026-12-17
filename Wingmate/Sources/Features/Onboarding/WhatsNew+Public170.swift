import Foundation

extension WhatsNew {
    /// The public 1.71.0 release (spec WN-4).
    static let publicSections1710: [WhatsNewSection] = [
        WhatsNewSection(title: "Menu bar", symbol: "menubar.rectangle", items: [
            WhatsNewItem(symbol: "eye.slash", title: "Hide menu bar icons",
                         text: "Add a hiding space in Settings › Menu bar, ⌘-drag icons to its left, and click it to hide or show them.")
        ]),
        WhatsNewSection(title: "Notch", symbol: "rectangle.topthird.inset.filled", items: [
            WhatsNewItem(symbol: "gauge.with.needle", title: "AI usage at the edge",
                         text: "Alone beside a rounded notch, it sits as close to the edge as the music.")
        ]),
        WhatsNewSection(title: "Fixed", symbol: "wrench.and.screwdriver", items: [
            WhatsNewItem(symbol: "cursorarrow", title: "No flickering pointer",
                         text: "Over text fields and links in other apps the pointer keeps its shape.")
        ])
    ]

    /// The public 1.70.0 release (spec WN-4).
    static let publicSections1700: [WhatsNewSection] = [
        WhatsNewSection(title: "Fixed", symbol: "wrench.and.screwdriver", items: [
            WhatsNewItem(symbol: "menubar.rectangle", title: "Menu bar color stays as you set it",
                         text: "Clicking into a text field no longer changes a color picked with Custom….")
        ])
    ]
}
