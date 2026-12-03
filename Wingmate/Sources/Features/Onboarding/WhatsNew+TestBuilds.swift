import Foundation

extension WhatsNew {
    /// The test builds after 1.21.0, newest first; merged into one entry at the next public release (spec WN-4).
    static let testBuilds112: [WhatsNewRelease] = [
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
