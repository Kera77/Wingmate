import Foundation

extension WhatsNew {
    /// The test builds after 1.13.0, newest first; merged into one entry at the next public release (spec WN-4).
    static let testBuilds112: [WhatsNewRelease] = [
        WhatsNewRelease(version: "1.13.9", items: [
            WhatsNewItem(symbol: "rectangle.stack", title: "Instant window switcher",
                         text: "A quick swipe switches at once, even after the Mac sat idle for a while."),
            WhatsNewItem(symbol: "checkmark.circle", title: "Claude finished tidies itself",
                         text: "It goes when you type into that session again; swiped down it shows the session's name and answer.")
        ]),
        WhatsNewRelease(version: "1.13.8", items: [
            WhatsNewItem(symbol: "chevron.down", title: "Snappier drop-downs",
                         text: "The tasks, usage and other lists beside the notch drop down as quickly as the badges' lists."),
            WhatsNewItem(symbol: "capsule", title: "Pill fixes",
                         text: "With the Pill style, the ⌃Space bar shows all its buttons and the AI usage ring stays inside.")
        ]),
        WhatsNewRelease(version: "1.13.7", items: [
            WhatsNewItem(symbol: "rectangle.2.swap", title: "Calmer module jumps",
                         text: "Jumping to a module further away fades straight to it, without the old one sliding past."),
            WhatsNewItem(symbol: "capsule", title: "Tabs that move alike",
                         text: "Every row of tabs now changes its content like the Notifications' tabs."),
            WhatsNewItem(symbol: "calendar", title: "Today, every time",
                         text: "Coming back to the Calendar puts today in the middle, and Join is a calmer green.")
        ]),
        WhatsNewRelease(version: "1.13.6", items: [
            WhatsNewItem(symbol: "capsule", title: "Hover in the button's shape",
                         text: "Pointing at a button highlights its own shape, and the module icons no longer touch the selected one."),
            WhatsNewItem(symbol: "hand.point.up.left", title: "Taps only from the trackpad",
                         text: "The trackpad taps only for what you did on it, not for a mouse or a Magic Mouse."),
            WhatsNewItem(symbol: "calendar", title: "Today in the middle",
                         text: "The calendar always opens on today, and the days beside it step down in size more clearly."),
            WhatsNewItem(symbol: "info.circle", title: "Help on the right",
                         text: "The i in the AI header sits on the right and unfolds to the left, straight out of the i.")
        ]),
        WhatsNewRelease(version: "1.13.5", items: [
            WhatsNewItem(symbol: "info.circle", title: "Help that unfolds",
                         text: "Point at the i in the AI header to see what it does; click it again to go back to a new chat."),
            WhatsNewItem(symbol: "rectangle.righthalf.inset.filled", title: "Steady top row",
                         text: "Switching to a smaller module no longer leaves a gap among the buttons beside the notch.")
        ]),
        WhatsNewRelease(version: "1.13.4", items: [
            WhatsNewItem(symbol: "book", title: "Help without AI",
                         text: "Browse the guide in Wingmate Help searches the user guide on your Mac, no Claude or ChatGPT needed.")
        ]),
        WhatsNewRelease(version: "1.13.3", items: [
            WhatsNewItem(symbol: "info.circle", title: "Help from the top row",
                         text: "The i before the gear opens Wingmate Help; in the AI header the lifebuoy is now an i too."),
            WhatsNewItem(symbol: "text.bubble", title: "Finished task under the notch",
                         text: "A swipe down on \"Claude finished\" opens the task below the notch, and a swipe up folds it away there.")
        ]),
        WhatsNewRelease(version: "1.13.2", items: [
            WhatsNewItem(symbol: "square.and.arrow.up.on.square", title: "Export and import settings",
                         text: "Settings › General › Backup saves your settings to a file and brings them back, also on another Mac."),
            WhatsNewItem(symbol: "calendar", title: "Stepped day sizes",
                         text: "In the day strip the picked day is the largest and the days beside it a little smaller."),
            WhatsNewItem(symbol: "info.circle", title: "Wingmate Help",
                         text: "The i in the AI module answers how Wingmate works, with your own Claude or ChatGPT.")
        ]),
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
