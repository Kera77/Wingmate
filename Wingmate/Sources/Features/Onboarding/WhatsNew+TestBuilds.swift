import Foundation

extension WhatsNew {
    /// The test builds after 1.18.0, newest first; merged into one entry at the next public release (spec WN-4).
    static let testBuilds112: [WhatsNewRelease] = [
        WhatsNewRelease(version: "1.18.1", items: [
            WhatsNewItem(symbol: "gauge.with.dots.needle.50percent", title: "Usage of the AI you use",
                         text: "The ring beside the notch follows Claude or ChatGPT, whichever is working; both show as two rings."),
            WhatsNewItem(symbol: "pin", title: "Pin each AI",
                         text: "Show at notch pins the AI whose tab is open, Claude and ChatGPT each on their own."),
            WhatsNewItem(symbol: "questionmark.bubble", title: "Two apps asking",
                         text: "Questions from the Claude app and VS Code stay under the notch together."),
            WhatsNewItem(symbol: "macwindow.on.rectangle", title: "Overlapping windows",
                         text: "Focus follows mouse no longer types into a window half hidden behind the one in front.")
        ])
    ]
}
