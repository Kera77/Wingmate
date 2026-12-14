import Foundation

extension WhatsNew {
    /// The public 1.61.0 release (spec WN-4).
    static let publicSections1610: [WhatsNewSection] = [
        WhatsNewSection(title: "Changes", symbol: "paintbrush", items: [
            WhatsNewItem(symbol: "eye", title: "Sharp beside the notch",
                         text: "The items beside a tall MacBook notch are drawn at their own size again, sharp."),
            WhatsNewItem(symbol: "cursorarrow.rays", title: "Icons react to hover",
                         text: "Every icon beside the closed notch grows a little under the pointer, like the badges.")
        ]),
        WhatsNewSection(title: "Fixes", symbol: "wrench.and.screwdriver", items: [
            WhatsNewItem(symbol: "square.grid.3x1.below.line.grid.1x2", title: "Module switcher",
                         text: "A three-finger swipe up shows the module row even when the pointer is away from the notch."),
            WhatsNewItem(symbol: "menubar.rectangle", title: "Menu bar colour",
                         text: "The tinted menu bar is hidden while a full-screen app is in front.")
        ])
    ]
}
