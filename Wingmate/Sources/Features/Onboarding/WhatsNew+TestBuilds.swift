import Foundation

extension WhatsNew {
    /// The test builds after 1.11.0, newest first; merged into one entry at the next public release (spec WN-4).
    static let testBuilds111: [WhatsNewRelease] = [
        WhatsNewRelease(version: "1.11.1", items: [
            WhatsNewItem(symbol: "cup.and.saucer.fill", title: "Keep Awake in the top row",
                         text: "Click the cup and pick how long to keep the Mac awake: 30 min, 1 or 2 hours, "
                             + "Custom… or Indefinitely."),
            WhatsNewItem(symbol: "battery.25percent", title: "Keep Awake knows when to stop",
                         text: "The time left shows beside the notch, hover it to Stop; it turns itself off below 20% battery.")
        ])
    ]
}
