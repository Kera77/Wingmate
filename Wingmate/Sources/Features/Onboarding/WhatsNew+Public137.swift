import Foundation

extension WhatsNew {
    /// 1.37.0: removing sessions, deploys first, adding tasks with a date, steadier badges (spec WN-4).
    static let publicSections1370: [WhatsNewSection] = [
        WhatsNewSection(title: "AI sessions", symbol: "sparkles", items: [
            WhatsNewItem(symbol: "xmark.circle", title: "Remove a session",
                         text: "Hover a session's row and click its X, or swipe up on one session's drop-down."),
            WhatsNewItem(symbol: "shippingbox", title: "Deploys first",
                         text: "Sessions with a deploy now stand right after the usage, the others after them.")
        ]),
        WhatsNewSection(title: "Reminders", symbol: "checklist", items: [
            WhatsNewItem(symbol: "plus.circle", title: "New task from the counter",
                         text: "New task at the bottom of the tasks drop-down opens Reminders ready to type."),
            WhatsNewItem(symbol: "calendar.badge.clock", title: "Date while adding",
                         text: "The calendar button beside New task sets the day and time before you press Enter.")
        ]),
        WhatsNewSection(title: "Notch", symbol: "rectangle.topthird.inset.filled", items: [
            WhatsNewItem(symbol: "app.badge", title: "Calmer badges",
                         text: "A badge whose number only drops and rises back no longer keeps pulsing."),
            WhatsNewItem(symbol: "ipad", title: "No iPad brightness",
                         text: "An iPad used as a display is no longer offered a brightness slider it cannot follow.")
        ])
    ]
}
