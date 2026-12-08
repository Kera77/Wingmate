import Foundation

extension WhatsNew {
    /// 1.31.0: the 1.30.1–1.30.4 test builds and Teams mark as read in one entry (spec WN-4).
    static let publicSections1310: [WhatsNewSection] = [
        WhatsNewSection(title: "Teams", symbol: "bubble.left.and.text.bubble.right", items: [
            WhatsNewItem(symbol: "bubble.left.and.text.bubble.right", title: "Teams like Beeper",
                         text: "Reads the Teams app too: chats on the left, the conversation and a reply field on the right."),
            WhatsNewItem(symbol: "sidebar.left", title: "Teams without the list",
                         text: "Hide the Teams chat list to see only the unread chats as cards you can open and answer."),
            WhatsNewItem(symbol: "checkmark", title: "Mark as read",
                         text: "The tick on an unread Teams card, or right-click in the list, marks the chat read.")
        ]),
        WhatsNewSection(title: "AI", symbol: "capsule", items: [
            WhatsNewItem(symbol: "gauge.with.needle", title: "AI like a countdown",
                         text: "The usage number's outline fills with the usage, the same size as a meeting countdown."),
            WhatsNewItem(symbol: "link", title: "Joined AI capsules",
                         text: "The usage and session capsules are joined by a thin line at the top and bottom."),
            WhatsNewItem(symbol: "shippingbox", title: "Not deployed yet",
                         text: "A session that changed files shows a white box instead of the green tick until a deploy finishes.")
        ]),
        WhatsNewSection(title: "Notch", symbol: "rectangle.topthird.inset.filled", items: [
            WhatsNewItem(symbol: "bolt", title: "Opens at once",
                         text: "The notch opens from its middle, without a wait after a pause too, and smoothly, without a shadow."),
            WhatsNewItem(symbol: "rectangle.2.swap", title: "Short swipe to the window behind",
                         text: "A short swipe goes to the covered window behind, and starts after a shorter travel."),
            WhatsNewItem(symbol: "lock", title: "Pin with a lock",
                         text: "Settings › Modules: the lock beside the eye pins a module, also from the swipe-up row."),
            WhatsNewItem(symbol: "sidebar.left", title: "Calmer left side",
                         text: "No meeting or Claude icon left of the notch; their capsules on the right are enough."),
            WhatsNewItem(symbol: "arrow.left.arrow.right", title: "Tabs slide both ways",
                         text: "Going back from Weather to Calendar, or Batteries to System, slides like going forward."),
            WhatsNewItem(symbol: "bubble.left.and.bubble.right", title: "Google Chat stays unread",
                         text: "Passing over a notification no longer reads its conversation.")
        ])
    ]
}
