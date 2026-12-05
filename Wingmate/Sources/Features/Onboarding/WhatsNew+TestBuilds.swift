import Foundation

extension WhatsNew {
    /// The test builds after 1.24.0, newest first; merged into one entry at the next public release (spec WN-4).
    static let testBuilds112: [WhatsNewRelease] = [
        WhatsNewRelease(version: "1.24.6", items: [
            WhatsNewItem(symbol: "menubar.rectangle", title: "Menu bar colour on the menu bar",
                         text: "The colour sits on the menu bar again, not in a strip below it."),
            WhatsNewItem(symbol: "battery.25percent", title: "Current battery level",
                         text: "The low battery warning shows the Mac's level right now."),
            WhatsNewItem(symbol: "rectangle.3.group", title: "Spencer layouts that fit",
                         text: "Layouts made for other displays are greyed out and never restored by themselves.")
        ]),
        WhatsNewRelease(version: "1.24.5", items: [
            WhatsNewItem(symbol: "menubar.rectangle", title: "Menu bar colour fixes",
                         text: "Titles stay white over the colour on macOS 26+; a gradient's middle colour shows beside the notch."),
            WhatsNewItem(symbol: "hand.draw", title: "Instant opening",
                         text: "The notch opens at once also after a few idle minutes, by swipe or by pointing.")
        ]),
        WhatsNewRelease(version: "1.24.4", items: [
            WhatsNewItem(symbol: "terminal", title: "Session state at the far end",
                         text: "The session's state now stands right of the usage ring."),
            WhatsNewItem(symbol: "menubar.rectangle", title: "White menu bar titles",
                         text: "Under a solid menu bar colour the titles and icons stay fully white, even on pure black.")
        ]),
        WhatsNewRelease(version: "1.24.3", items: [
            WhatsNewItem(symbol: "sun.horizon.fill", title: "My Day",
                         text: "Today's meetings, tasks and weather side by side; it drops down at the first unlock of the day."),
            WhatsNewItem(symbol: "terminal", title: "Session state beside the ring",
                         text: "Working, Ready or the deploy's step beside the usage ring; hover it for every session."),
            WhatsNewItem(symbol: "checklist", title: "Tasks next to the notch",
                         text: "The tasks counter stands right beside the notch, the usage ring at the far end."),
            WhatsNewItem(symbol: "menubar.rectangle", title: "Solid menu bar colour",
                         text: "Up to 100% when the menu bar's own background is off in System Settings.")
        ]),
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
