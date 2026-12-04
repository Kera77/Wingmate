import Foundation

extension WhatsNew {
    /// The test builds after 1.24.0, newest first; merged into one entry at the next public release (spec WN-4).
    static let testBuilds112: [WhatsNewRelease] = [
        WhatsNewRelease(version: "1.24.2", items: [
            WhatsNewItem(symbol: "hand.draw", title: "Swipe up to close",
                         text: "A two-finger swipe up over a module closes the notch; it also opens faster."),
            WhatsNewItem(symbol: "cursorarrow.motionlines", title: "Hover opens the notch again",
                         text: "Opening with a swipe down is now a choice in Settings › General."),
            WhatsNewItem(symbol: "cup.and.saucer.fill", title: "Awake until session ends",
                         text: "Keep Awake waits for every AI session, Claude Code and Codex alike.")
        ]),
        WhatsNewRelease(version: "1.24.1", items: [
            WhatsNewItem(symbol: "hand.draw", title: "Swipe down to open",
                         text: "Point at the notch and swipe down; Settings › General brings opening on hover back."),
            WhatsNewItem(symbol: "cup.and.saucer.fill", title: "Awake until Claude is done",
                         text: "Keep Awake can last while a Claude session or a deploy runs."),
            WhatsNewItem(symbol: "gauge.with.needle", title: "The usage ring rests too",
                         text: "It goes after five idle minutes and comes back with the next session."),
            WhatsNewItem(symbol: "camera.viewfinder", title: "The screenshot editor stays",
                         text: "A click elsewhere no longer closes it in the notch.")
        ])
    ]
}
