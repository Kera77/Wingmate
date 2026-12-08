import Foundation

extension WhatsNew {
    /// The test builds after 1.30.0, newest first; merged into one entry at the next public release (spec WN-4).
    static let testBuilds130: [WhatsNewRelease] = [
        WhatsNewRelease(version: "1.30.2", sections: [
            WhatsNewSection(title: "Notch", symbol: "rectangle.topthird.inset.filled", items: [
                WhatsNewItem(symbol: "gauge.with.needle", title: "AI like a countdown",
                             text: "The usage number's outline fills with the usage, the same size as a meeting countdown."),
                WhatsNewItem(symbol: "arrow.left.and.right", title: "Opens from the middle",
                             text: "The notch spreads from its middle to both sides, faster."),
                WhatsNewItem(symbol: "lock", title: "Pin with a lock",
                             text: "Settings › Modules: the lock beside the eye pins a module, also from the swipe-up row."),
                WhatsNewItem(symbol: "bubble.left.and.bubble.right", title: "Google Chat stays unread",
                             text: "Passing over a notification no longer reads its conversation.")
            ])
        ]),
        WhatsNewRelease(version: "1.30.1", sections: [
            WhatsNewSection(title: "Tabs", symbol: "rectangle.split.2x1", items: [
                WhatsNewItem(symbol: "arrow.left.arrow.right", title: "Tabs slide both ways",
                             text: "Going back from Weather to Calendar, or Batteries to System, slides like going forward.")
            ])
        ])
    ]
}
