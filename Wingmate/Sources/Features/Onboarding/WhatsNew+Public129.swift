import Foundation

extension WhatsNew {
    /// 1.29.0: the 1.28.1–1.28.7 test builds in one entry (spec WN-4).
    static let publicSections1290: [WhatsNewSection] = [
        WhatsNewSection(title: "AI", symbol: "capsule", items: [
            WhatsNewItem(symbol: "capsule", title: "One AI pill",
                         text: "Usage number with its ring and the session's icon share a pill; a deploy shows a dot per step."),
            WhatsNewItem(symbol: "list.bullet.rectangle", title: "Session details at once",
                         text: "Hovering the session icon shows the current session opened, with every deploy step."),
            WhatsNewItem(symbol: "arrow.right", title: "From usage to session",
                         text: "In Wings the limits drop down under the number, so you can move straight on to the session icon."),
            WhatsNewItem(symbol: "checkmark.circle", title: "Green tick, then gone",
                         text: "When the work is done a green tick shows, and the rings go two minutes later.")
        ]),
        WhatsNewSection(title: "Notch", symbol: "rectangle.topthird.inset.filled", items: [
            WhatsNewItem(symbol: "arrow.up.left.and.arrow.down.right", title: "Quicker pinch open",
                         text: "Pinching open a drop-down's module, such as Tasks, opens on a module that is already built."),
            WhatsNewItem(symbol: "wind", title: "Smoother drop-downs",
                         text: "The sessions drop-down folds away smoothly after you move off it."),
            WhatsNewItem(symbol: "bell.badge", title: "Notifications wait on the notch",
                         text: "With notices beside the notch, a new one waits while the pointer is on the notch.")
        ]),
        WhatsNewSection(title: "Calendar and tasks", symbol: "calendar", items: [
            WhatsNewItem(symbol: "hand.point.up", title: "Swipe a countdown away",
                         text: "Hover a meeting countdown and swipe up to hide it, no need to aim for the X."),
            WhatsNewItem(symbol: "video.fill", title: "Compact Join",
                         text: "Where \"Join\" does not fit, the button shows only the camera."),
            WhatsNewItem(symbol: "clock", title: "Due times in a column",
                         text: "In the tasks drop-down the due times line up in one column.")
        ])
    ]
}
