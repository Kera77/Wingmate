import Foundation

extension WhatsNew {
    /// The test builds after 1.18.0, newest first; merged into one entry at the next public release (spec WN-4).
    static let testBuilds112: [WhatsNewRelease] = [
        WhatsNewRelease(version: "1.18.3", items: [
            WhatsNewItem(symbol: "tray.and.arrow.up", title: "Drag from the Tray anywhere",
                         text: "Drop a tray file into a browser or Gmail to attach it, not only into Finder."),
            WhatsNewItem(symbol: "keyboard", title: "Instant Quick shortcuts",
                         text: "A quick press opens the module the moment you let go of the keys."),
            WhatsNewItem(symbol: "wingmate.notes", title: "New Notes icon and Beeper logos",
                         text: "Notes looks like Apple's Notes icon in white; Beeper shows the real network logos.")
        ]),
        WhatsNewRelease(version: "1.18.2", items: [
            WhatsNewItem(symbol: "arrowshape.turn.up.left", title: "Reply with a swipe down",
                         text: "On a chat card opened by hover, swipe down and type: the reply field takes it."),
            WhatsNewItem(symbol: "lock.open", title: "Pin goes with its module",
                         text: "A module that pinned the notch lets go when you move to another module."),
            WhatsNewItem(symbol: "text.rectangle", title: "Cleaner icons",
                         text: "Notes has an outlined icon like the others again; the Tray hover has no grey box, and Info is gone.")
        ]),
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
