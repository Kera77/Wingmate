import Foundation

extension WhatsNew {
    /// The test builds after 1.15.0, newest first; merged into one entry at the next public release (spec WN-4).
    static let testBuilds112: [WhatsNewRelease] = [
        WhatsNewRelease(version: "1.15.1", items: [
            WhatsNewItem(symbol: "character.cursor.ibeam", title: "Name your saved clips",
                         text: "Clipboard › Saved: give an item a name; it shows small above it and search finds it."),
            WhatsNewItem(symbol: "xmark.circle", title: "Stop the pomodoro",
                         text: "An × on the pomodoro and in its controls beside the notch stops it for good."),
            WhatsNewItem(symbol: "note.text", title: "All iCloud in Notes",
                         text: "All your notes in one list, always on top, like in Apple Notes."),
            WhatsNewItem(symbol: "paintbrush", title: "Cleaner details",
                         text: "Design picker from edge to edge, red AI warning without a frame, plain chat icons, softer tray names.")
        ])
    ]
}
