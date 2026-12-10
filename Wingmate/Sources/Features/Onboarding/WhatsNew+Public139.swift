import Foundation

extension WhatsNew {
    /// 1.39.0: the tour's Full setup, a clearer page link field (spec WN-4).
    static let publicSections1390: [WhatsNewSection] = [
        WhatsNewSection(title: "New", symbol: "sparkles", items: [
            WhatsNewItem(symbol: "list.bullet.rectangle", title: "Full setup in the tour",
                         text: "The tour can walk you through every module and setting, one page each, or stay quick."),
            WhatsNewItem(symbol: "checkmark.circle", title: "Terminal tells you when it's done",
                         text: "A long command shows a tick or a cross beside the notch; failures can be explained by the AI."),
            WhatsNewItem(symbol: "rectangle.split.2x1", title: "Split terminal and saved commands",
                         text: "⌘D puts two shells side by side, ⚡ runs your saved commands, ⌘F finds, tabs come back after a restart.")
        ]),
        WhatsNewSection(title: "Fixes", symbol: "wrench.and.screwdriver", items: [
            WhatsNewItem(symbol: "link", title: "Clearer page link field",
                         text: "In Settings › Clipboard the site field has a frame and says where to type."),
            WhatsNewItem(symbol: "pin", title: "Top row stays by the notch",
                         text: "When a module grows, its icons and buttons stay next to the notch."),
            WhatsNewItem(symbol: "dock.rectangle", title: "Dock without delay",
                         text: "Hide Dock now brings the Dock back the moment the pointer reaches the edge."),
            WhatsNewItem(symbol: "arrow.up", title: "Sessions always swipe away",
                         text: "Swipe up removes the session under the pointer, however many are shown."),
            WhatsNewItem(symbol: "checkmark.circle", title: "Old sessions stay gone",
                         text: "Sessions done for ten minutes leave the list and come back only when they work again.")
        ])
    ]
}
