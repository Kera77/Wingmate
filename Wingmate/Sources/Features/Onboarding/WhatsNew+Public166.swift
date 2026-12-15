import Foundation

extension WhatsNew {
    /// The public 1.66.0 release (spec WN-4).
    static let publicSections1660: [WhatsNewSection] = [
        WhatsNewSection(title: "New", symbol: "sparkles", items: [
            WhatsNewItem(symbol: "capsule", title: "Modules in the pill",
                         text: "On a display without a notch your modules can stand in the pill: swipe down on one to open it.",
                         settings: .appearance),
            WhatsNewItem(symbol: "trash", title: "Empty the Trash from the Tray",
                         text: "In the large Tray a bin button beside Trash empties it, after asking once.")
        ]),
        WhatsNewSection(title: "Changes", symbol: "wand.and.stars", items: [
            WhatsNewItem(symbol: "bubble.left.and.bubble.right", title: "Teams notifications and badge",
                         text: "Teams messages show by default, and its badge counts them even while Teams has its chat list folded.",
                         settings: .chats),
            WhatsNewItem(symbol: "paintbrush", title: "Smooth opening with Follow the notch",
                         text: "The notch no longer stutters while the gradient follows it, and less color reaches out beside it.",
                         settings: .menuBar),
            WhatsNewItem(symbol: "tray.full", title: "Whole file names in the Tray",
                         text: "Click a tile to widen it to its full name. Names no longer pop up when you point at a file."),
            WhatsNewItem(symbol: "gearshape", title: "Swipe up closes Settings",
                         text: "Settings in the notch close with a two-finger swipe up, like every module.")
        ])
    ]
}
