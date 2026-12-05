import Foundation

extension WhatsNew {
    /// The test builds after 1.25.0, newest first; merged into one entry at the next public release (spec WN-4).
    static let testBuilds112: [WhatsNewRelease] = [
        WhatsNewRelease(version: "1.25.1", items: [
            WhatsNewItem(symbol: "rectangle.split.3x1", title: "Notch follows Space switches",
                         text: "Swipe to another Space and the notch closes in from both sides, then opens when you arrive."),
            WhatsNewItem(symbol: "terminal", title: "Session state as an icon",
                         text: "Beside the ring an icon shows the session; hover it and the full text unfolds to the right."),
            WhatsNewItem(symbol: "arrow.clockwise", title: "Restart to free swap",
                         text: "Under a memory or swap warning, ↻ quits an app and opens it again to free what it swapped out.")
        ])
    ]
}
