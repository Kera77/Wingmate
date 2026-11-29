import Foundation

extension WhatsNew {
    /// The test builds after 1.13.0, newest first; merged into one entry at the next public release (spec WN-4).
    static let testBuilds112: [WhatsNewRelease] = [
        WhatsNewRelease(version: "1.13.1", items: [
            WhatsNewItem(symbol: "arrow.clockwise", title: "Restart Keep Awake",
                         text: "Hover the cup beside the notch: Restart starts the same length over, Stop turns it off."),
            WhatsNewItem(symbol: "text.bubble", title: "Finished task after long work",
                         text: "A swipe down on \"Claude finished\" shows the task again after one long piece of work."),
            WhatsNewItem(symbol: "macwindow", title: "No grey module on quick reopen",
                         text: "Opening and closing the notch quickly, by hover or shortcut, always shows the module's content.")
        ])
    ]
}
