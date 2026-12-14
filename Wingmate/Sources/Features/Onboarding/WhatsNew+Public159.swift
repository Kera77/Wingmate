import Foundation

extension WhatsNew {
    /// The public 1.59.0 release (spec WN-4).
    static let publicSections1590: [WhatsNewSection] = [
        WhatsNewSection(title: "Changes", symbol: "paintbrush", items: [
            WhatsNewItem(symbol: "eye", title: "Sharper beside the notch",
                         text: "Beside a tall MacBook notch the items are sharp again and a little smaller.")
        ])
    ]
}
