import Foundation

extension WhatsNew {
    /// 1.22.0: what the test builds 1.21.1…1.21.4 brought, and the fixes released with it.
    static let publicSections1220: [WhatsNewSection] = [
        WhatsNewSection(title: "Calendar and tasks", symbol: "calendar", items: [
            WhatsNewItem(symbol: "calendar.badge.plus", title: "Block time in your calendar",
                         text: "Click + in the Calendar or drag over the day's timeline; it syncs to your Google Calendar."),
            WhatsNewItem(symbol: "person.crop.circle", title: "Default calendar",
                         text: "The form shows the calendar it adds to; pick another there and it stays the default."),
            WhatsNewItem(symbol: "calendar", title: "Current meeting on top",
                         text: "The calendar list opens at the meeting in progress or the next one again."),
            WhatsNewItem(symbol: "checklist", title: "The whole month in tasks",
                         text: "A task's date picker always shows the whole month, the first week included.")
        ]),
        WhatsNewSection(title: "Notch", symbol: "rectangle.topthird.inset.filled", items: [
            WhatsNewItem(symbol: "tray.and.arrow.down", title: "Downloads open the Tray",
                         text: "Right after a download the next opening shows the Tray first, with the file on top."),
            WhatsNewItem(symbol: "arrow.up.left.and.arrow.down.right", title: "Quicker pinch opening",
                         text: "A pinch opens the module itself as soon as the fingers start to move."),
            WhatsNewItem(symbol: "rectangle.on.rectangle", title: "First switch is quick",
                         text: "The switcher keeps the app you go back to awake, so the first swipe after a break switches at once."),
            WhatsNewItem(symbol: "textformat", title: "Sharp text everywhere",
                         text: "Tiles, the calendar and the notch rows sit on whole pixels: nothing blurry on external displays.")
        ]),
        WhatsNewSection(title: "AI usage", symbol: "circle.dashed", items: [
            WhatsNewItem(symbol: "circle.dashed", title: "Deploys on the usage ring",
                         text: "While a deploy runs, the ring splits into its steps: green done, blue now, grey still to come."),
            WhatsNewItem(symbol: "shippingbox", title: "Any project's deploy",
                         text: "Claude Code reports deploys in every project with their own steps; turn it off in Settings › General."),
            WhatsNewItem(symbol: "percent", title: "White usage number",
                         text: "The number in the usage ring is white, orange from 70% and red from 90%.")
        ])
    ]
}
