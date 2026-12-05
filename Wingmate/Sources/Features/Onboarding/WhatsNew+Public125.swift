import Foundation

extension WhatsNew {
    /// 1.25.0: the 1.24.1…1.24.6 test builds in one entry (spec WN-4).
    static let publicSections1250: [WhatsNewSection] = [
        WhatsNewSection(title: "Opening and closing", symbol: "hand.draw", items: [
            WhatsNewItem(symbol: "hand.draw", title: "Swipe to open and close",
                         text: "Swipe down at the notch to open, up to close; opening on hover is in Settings › General."),
            WhatsNewItem(symbol: "bolt.fill", title: "Instant opening",
                         text: "The notch opens at once, also after a few idle minutes.")
        ]),
        WhatsNewSection(title: "My Day and sessions", symbol: "sun.horizon.fill", items: [
            WhatsNewItem(symbol: "sun.horizon.fill", title: "My Day",
                         text: "Today's meetings, tasks and weather side by side; it drops down at the first unlock of the day."),
            WhatsNewItem(symbol: "terminal", title: "Session state beside the ring",
                         text: "Working, Ready or the deploy's step right of the usage ring; hover it for every session."),
            WhatsNewItem(symbol: "gauge.with.needle", title: "The usage ring rests too",
                         text: "It goes after five idle minutes and comes back with the next session."),
            WhatsNewItem(symbol: "cup.and.saucer.fill", title: "Awake until sessions end",
                         text: "Keep Awake can last while any AI session or a deploy runs.")
        ]),
        WhatsNewSection(title: "Menu bar, battery and more", symbol: "menubar.rectangle", items: [
            WhatsNewItem(symbol: "menubar.rectangle", title: "Solid menu bar colour",
                         text: "Up to 100% with the menu bar's background off; titles stay white, and a gradient skips the notch."),
            WhatsNewItem(symbol: "battery.25percent", title: "Current battery level",
                         text: "The low battery warning shows the Mac's level right now."),
            WhatsNewItem(symbol: "rectangle.3.group", title: "Spencer layouts that fit",
                         text: "Layouts made for other displays are greyed out and never restored by themselves."),
            WhatsNewItem(symbol: "checklist", title: "Tasks next to the notch",
                         text: "The tasks counter stands right beside the notch."),
            WhatsNewItem(symbol: "camera.viewfinder", title: "The screenshot editor stays",
                         text: "A click elsewhere no longer closes it in the notch.")
        ])
    ]
}
