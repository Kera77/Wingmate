import Foundation

extension WhatsNew {
    /// The test builds after 1.19.0, newest first; merged into one entry at the next public release (spec WN-4).
    static let testBuilds112: [WhatsNewRelease] = [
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
