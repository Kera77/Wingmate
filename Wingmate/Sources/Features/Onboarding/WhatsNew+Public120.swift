import Foundation

extension WhatsNew {
    /// 1.20.0: what the test builds 1.19.1…1.19.5 brought, with the cursor fix.
    static let publicSections1200: [WhatsNewSection] = [
        WhatsNewSection(title: "Home tiles", symbol: "square.grid.2x2", items: [
            WhatsNewItem(symbol: "square.grid.2x2", title: "Tiles from the notch",
                         text: "Right-click the Home › Add Tiles: a searchable drawer opens under it; drag a tile in or click +."),
            WhatsNewItem(symbol: "arrow.up.left.and.arrow.down.right", title: "Resize tiles",
                         text: "One tile, up to three sizes: drag its corner in Arrange Home, or pick Size from its right-click menu."),
            WhatsNewItem(symbol: "calendar.day.timeline.left", title: "New tiles",
                         text: "Day, Planner, Claude and ChatGPT usage, Files from any folder, the Mac in Devices, one shortcut alone."),
            WhatsNewItem(symbol: "checkmark.circle.fill", title: "Fuller tiles you can use",
                         text: "Names beside the icon, tick off tasks, sort and quit in Top processes, Days up to 5×3.")
        ]),
        WhatsNewSection(title: "Chats and calls", symbol: "bubble.left.and.bubble.right", items: [
            WhatsNewItem(symbol: "bubble.left.and.bubble.right", title: "Whole conversations",
                         text: "An opened chat shows all of it; swipe down on a chat badge to open it; replies close 5 s after you leave."),
            WhatsNewItem(symbol: "checkmark.circle.fill", title: "Mark as read, with undo",
                         text: "The tick on a Beeper or Google Chat card reads it at once; the ✕ undoes it, then it folds away."),
            WhatsNewItem(symbol: "phone.fill", title: "Calls and Google Chat",
                         text: "Calls show only in the notch; Google Chat's count on its tab; Teams is found on any Space.")
        ]),
        WhatsNewSection(title: "Tools and more", symbol: "wrench.and.screwdriver", items: [
            WhatsNewItem(symbol: "eurosign.circle", title: "Currencies",
                         text: "The Calculator converts at the MNB's daily rate: 10 huf to eur, €10 in huf."),
            WhatsNewItem(symbol: "square.stack.3d.up.fill", title: "Shortcuts in Tools",
                         text: "Right-click a shortcut › Add to Tools; Tools tiles drag in any direction."),
            WhatsNewItem(symbol: "rectangle.2.swap", title: "Instant switching",
                         text: "The window switcher brings the chosen app forward at once; Mail's badge lists its unread messages."),
            WhatsNewItem(symbol: "cursorarrow", title: "Steady cursor, sharp text",
                         text: "The text cursor shows only over a field; notifications are sharp on external displays.")
        ])
    ]
}
