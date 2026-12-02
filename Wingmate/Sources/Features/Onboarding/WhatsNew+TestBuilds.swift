import Foundation

extension WhatsNew {
    /// The test builds after 1.19.0, newest first; merged into one entry at the next public release (spec WN-4).
    static let testBuilds112: [WhatsNewRelease] = [
        WhatsNewRelease(version: "1.19.5", items: [
            WhatsNewItem(symbol: "rectangle.2.swap", title: "Instant switching",
                         text: "The window switcher brings the chosen app forward at once, even after a long pause."),
            WhatsNewItem(symbol: "bubble.left.and.bubble.right.fill", title: "Google Chat and Teams",
                         text: "Google Chat's unread count on its tab and the Unread tile; Teams is found on any Space."),
            WhatsNewItem(symbol: "cursorarrow", title: "Steady cursor",
                         text: "Over fields and tiles the cursor keeps one look, on every display."),
            WhatsNewItem(symbol: "checkmark.circle.fill", title: "Marked as read folds away",
                         text: "Left alone, a ticked card folds up and goes when its three seconds end.")
        ]),
        WhatsNewRelease(version: "1.19.4", items: [
            WhatsNewItem(symbol: "phone.fill", title: "Calls without the macOS banner",
                         text: "An incoming call shows only in the notch; the macOS banner stays hidden."),
            WhatsNewItem(symbol: "checkmark.circle.fill", title: "Mark as read, with undo",
                         text: "The tick on a Beeper or Google Chat card reads it at once; the ✕ undoes it for three seconds."),
            WhatsNewItem(symbol: "square.grid.3x3.fill", title: "Named, fuller tiles",
                         text: "Tile names beside the icon, two rows of Quick toggles, a full Month, Days up to 5×3."),
            WhatsNewItem(symbol: "textformat", title: "Sharp text",
                         text: "Notifications are sharp on external displays, and the text cursor no longer flickers.")
        ]),
        WhatsNewRelease(version: "1.19.3", items: [
            WhatsNewItem(symbol: "calendar.day.timeline.left", title: "Day tile",
                         text: "The Calendar module on a Home tile: the day strip on top, the day's meetings under it."),
            WhatsNewItem(symbol: "checkmark.circle.fill", title: "Tick off on the Home",
                         text: "Reminders and to-dos tiles: tick a task and it is checked off and goes."),
            WhatsNewItem(symbol: "cpu", title: "Top processes, your way",
                         text: "Sort by Memory or CPU on the tile, and quit an app with its ✕."),
            WhatsNewItem(symbol: "square.grid.3x3.fill", title: "Fuller tiles",
                         text: "Agenda shows the next days, Week its events, Quick toggles fills its tile; usage tiles name their AI.")
        ]),
        WhatsNewRelease(version: "1.19.2", items: [
            WhatsNewItem(symbol: "square.stack.3d.up.fill", title: "A shortcut in Tools",
                         text: "Right-click a shortcut › Add to Tools; on the Home, the Shortcuts tile can show just one."),
            WhatsNewItem(symbol: "arrow.up.left.and.arrow.down.right", title: "Smoother arranging",
                         text: "Arrange Home keeps its size, one row taller, and resizes wider too; tiles follow their corner."),
            WhatsNewItem(symbol: "envelope.fill", title: "Mail badge list",
                         text: "Pointing at Mail's badge lists its unread messages."),
            WhatsNewItem(symbol: "bubble.left.fill", title: "Replies close by themselves",
                         text: "Typing a reply, the notch closes 5 seconds after the pointer leaves it.")
        ]),
        WhatsNewRelease(version: "1.19.1", items: [
            WhatsNewItem(symbol: "square.grid.2x2", title: "Tiles from the notch",
                         text: "Right-click the Home › Add Tiles: a searchable drawer opens under it; "
                             + "drag a tile in or click +."),
            WhatsNewItem(symbol: "arrow.up.left.and.arrow.down.right", title: "Resize tiles",
                         text: "One tile, up to three sizes: in Arrange Home drag a tile's corner, "
                             + "or pick Size from its right-click menu."),
            WhatsNewItem(symbol: "calendar", title: "Planner, AI apps and more",
                         text: "A Calendar-like Planner tile, Claude and ChatGPT usage side by side, "
                             + "Files from any folder, the Mac in Devices."),
            WhatsNewItem(symbol: "eurosign.circle", title: "Currencies",
                         text: "The Calculator converts at the MNB's daily rate: 10 huf to eur, €10 in huf; "
                             + "alone 10 eur shows in forints."),
            WhatsNewItem(symbol: "bubble.left.and.bubble.right", title: "Whole conversations",
                         text: "An opened chat makes the notch tall enough for all of it; swipe down on a chat badge to open it."),
            WhatsNewItem(symbol: "square.grid.3x3", title: "Quick toggles drag freely",
                         text: "Dragged tiles follow the pointer in any direction, across too.")
        ])
    ]
}
