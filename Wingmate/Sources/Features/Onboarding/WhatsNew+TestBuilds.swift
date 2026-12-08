import Foundation

extension WhatsNew {
    /// The test builds after 1.31.0, newest first; merged into one entry at the next public release (spec WN-4).
    static let testBuilds131: [WhatsNewRelease] = [
        WhatsNewRelease(version: "1.31.2", sections: [
            WhatsNewSection(title: "Notch", symbol: "rectangle.topthird.inset.filled", items: [
                WhatsNewItem(symbol: "capsule", title: "Even island frame",
                             text: "The Black design's frame is equally strong all round the open panel.")
            ])
        ]),
        WhatsNewRelease(version: "1.31.1", sections: [
            WhatsNewSection(title: "Notch", symbol: "rectangle.topthird.inset.filled", items: [
                WhatsNewItem(symbol: "capsule", title: "Dynamic Island frame",
                             text: "The Black design gets a grey frame around the open panel, like the iPhone's Dynamic Island."),
                WhatsNewItem(symbol: "hand.draw", title: "Swipe up closes at once",
                             text: "A swipe up closes the notch right after opening it too."),
                WhatsNewItem(symbol: "text.magnifyingglass", title: "Sharp notifications",
                             text: "The notifications module's text is sharp again on every display; the iPad menu stays under its button.")
            ])
        ])
    ]
}
