import Foundation

extension WhatsNew {
    /// The test builds after 1.30.0, newest first; merged into one entry at the next public release (spec WN-4).
    static let testBuilds130: [WhatsNewRelease] = [
        WhatsNewRelease(version: "1.30.4", sections: [
            WhatsNewSection(title: "Notch", symbol: "rectangle.topthird.inset.filled", items: [
                WhatsNewItem(symbol: "bolt", title: "Opens at once",
                             text: "The notch and the switcher open without a wait after a pause too, and smoothly, without a shadow."),
                WhatsNewItem(symbol: "sidebar.left", title: "Teams without the list",
                             text: "Hide the Teams chat list to see only the unread chats as cards you can open and answer."),
                WhatsNewItem(symbol: "rectangle.2.swap", title: "Short swipe to the window behind",
                             text: "A short swipe goes to the covered window behind, not to the one beside.")
            ])
        ]),
        WhatsNewRelease(version: "1.30.3", sections: [
            WhatsNewSection(title: "Notch", symbol: "rectangle.topthird.inset.filled", items: [
                WhatsNewItem(symbol: "bubble.left.and.text.bubble.right", title: "Teams like Beeper",
                             text: "Reads the Teams app too: chats on the left, the conversation and a reply field on the right."),
                WhatsNewItem(symbol: "shippingbox", title: "Not deployed yet",
                             text: "A session that changed files shows a white box instead of the green tick until a deploy finishes."),
                WhatsNewItem(symbol: "link", title: "Joined AI capsules",
                             text: "The usage and session capsules are joined by a thin line at the top and bottom."),
                WhatsNewItem(symbol: "sidebar.left", title: "Calmer left side",
                             text: "No meeting or Claude icon left of the notch; their capsules on the right are enough.")
            ])
        ]),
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
