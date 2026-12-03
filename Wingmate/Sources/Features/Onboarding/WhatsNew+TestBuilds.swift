import Foundation

extension WhatsNew {
    /// The test builds after 1.21.0, newest first; merged into one entry at the next public release (spec WN-4).
    static let testBuilds112: [WhatsNewRelease] = [
        WhatsNewRelease(version: "1.21.4", items: [
            WhatsNewItem(symbol: "calendar.badge.plus", title: "Block time in your calendar",
                         text: "Click + in the Calendar or drag over the day's timeline; it syncs to your Google Calendar.")
        ]),
        WhatsNewRelease(version: "1.21.3", items: [
            WhatsNewItem(symbol: "circle.dashed", title: "Deploys on the usage ring",
                         text: "While a deploy runs, the ring splits into its steps: green done, blue now, grey still to come."),
            WhatsNewItem(symbol: "shippingbox", title: "Any project's deploy",
                         text: "Claude Code reports deploys in every project with their own steps; turn it off in Settings › General."),
            WhatsNewItem(symbol: "percent", title: "White usage number",
                         text: "The number in the usage ring is white, orange from 70% and red from 90%.")
        ]),
        WhatsNewRelease(version: "1.21.2", items: [
            WhatsNewItem(symbol: "calendar", title: "Current meeting on top",
                         text: "The calendar list opens at the meeting in progress or the next one again."),
            WhatsNewItem(symbol: "textformat", title: "Sharp text everywhere",
                         text: "Tiles, the calendar and the notch rows sit on whole pixels: nothing blurry on external displays."),
            WhatsNewItem(symbol: "arrow.up.left.and.arrow.down.right", title: "Quicker pinch opening",
                         text: "A pinch opens the module itself, faster, without the previous module behind it.")
        ]),
        WhatsNewRelease(version: "1.21.1", items: [
            WhatsNewItem(symbol: "arrow.up.left.and.arrow.down.right", title: "Pinch opens at once",
                         text: "Spreading two fingers over a drop-down, badge or tile opens it as soon as the fingers start to move."),
            WhatsNewItem(symbol: "rectangle.on.rectangle", title: "First switch is quick",
                         text: "The switcher keeps the app you go back to awake, so the first swipe after a break switches at once."),
            WhatsNewItem(symbol: "square.split.2x1", title: "Smooth module changes",
                         text: "Switching between modules of different sizes no longer flashes the panel darker.")
        ])
    ]
}
