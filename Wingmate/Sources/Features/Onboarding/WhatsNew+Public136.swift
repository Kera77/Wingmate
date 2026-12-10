import Foundation

extension WhatsNew {
    /// 1.36.0: a frame per Claude Code session, the Google Chat app download, the green tick (spec WN-4).
    static let publicSections1360: [WhatsNewSection] = [
        WhatsNewSection(title: "AI sessions", symbol: "sparkles", items: [
            WhatsNewItem(symbol: "circle.grid.3x3", title: "A frame for every session",
                         text: "Each running Claude Code session gets its own frame beside the usage; hover one to see just that session."),
            WhatsNewItem(symbol: "plus.circle", title: "More behind a +",
                         text: "When the frames do not fit before the menu bar's icons, the rest wait behind a +N.")
        ]),
        WhatsNewSection(title: "Google Chat", symbol: "bubble.left.and.bubble.right", items: [
            WhatsNewItem(symbol: "checkmark.circle.fill", title: "Green tick",
                         text: "The tick turns green for a few seconds; click it again to undo, or leave it and the card goes."),
            WhatsNewItem(symbol: "arrow.down.circle", title: "Download the app",
                         text: "Settings › Chats › Google Chat downloads or updates the Google Chat app.")
        ])
    ]
}
