import Foundation

extension WhatsNew {
    /// 1.26.0: the 1.25.1 test build and the switcher fix in one entry (spec WN-4).
    static let publicSections1260: [WhatsNewSection] = [
        WhatsNewSection(title: "Switching", symbol: "rectangle.stack", items: [
            WhatsNewItem(symbol: "rectangle.stack", title: "The first swipe always switches",
                         text: "Even after a long pause the window switcher switches on the first swipe."),
            WhatsNewItem(symbol: "rectangle.split.3x1", title: "Notch follows Space switches",
                         text: "Swipe to another Space and the notch closes in from both sides, then opens when you arrive.")
        ]),
        WhatsNewSection(title: "Sessions and memory", symbol: "terminal", items: [
            WhatsNewItem(symbol: "terminal", title: "Session state as an icon",
                         text: "Beside the ring an icon shows the session; hover it and the full text unfolds to the right."),
            WhatsNewItem(symbol: "arrow.clockwise", title: "Restart to free swap",
                         text: "Under a memory or swap warning, ↻ quits an app and opens it again to free what it swapped out.")
        ])
    ]
}
