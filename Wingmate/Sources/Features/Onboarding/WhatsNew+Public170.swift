import Foundation

extension WhatsNew {
    /// The public 1.70.0 release (spec WN-4).
    static let publicSections1700: [WhatsNewSection] = [
        WhatsNewSection(title: "Fixed", symbol: "wrench.and.screwdriver", items: [
            WhatsNewItem(symbol: "menubar.rectangle", title: "Menu bar color stays as you set it",
                         text: "Clicking into a text field no longer changes a color picked with Custom….")
        ])
    ]
}
