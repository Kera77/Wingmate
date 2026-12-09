import Foundation

extension WhatsNew {
    /// The test builds after 1.32.0, newest first; merged into one entry at the next public release (spec WN-4).
    static let testBuilds132: [WhatsNewRelease] = [
        WhatsNewRelease(version: "1.32.6", sections: [
            WhatsNewSection(title: "Notch", symbol: "rectangle.topthird.inset.filled", items: [
                WhatsNewItem(symbol: "hand.draw", title: "Swipe up closes pinned modules",
                             text: "A two-finger swipe up closes the notch even when it is pinned."),
                WhatsNewItem(symbol: "hand.tap", title: "One tap for the module switcher",
                             text: "Swiping up to pick a module taps once; moving to another module taps again."),
                WhatsNewItem(symbol: "key.fill", title: "Password pop-ups stay open",
                             text: "While the password AutoFill pop-up shows, focus follows mouse waits for a click."),
                WhatsNewItem(symbol: "tray", title: "Calm Tray while dragging",
                             text: "Files you drag over in the Tray no longer light up or show their names.")
            ]),
            WhatsNewSection(title: "Chats", symbol: "bubble.left.and.bubble.right", items: [
                WhatsNewItem(symbol: "bubble.left.and.text.bubble.right", title: "Google Chat app",
                             text: "The Google Chat Mac app works like the web app: unread chats, badge and replies.")
            ])
        ]),
        WhatsNewRelease(version: "1.32.5", sections: [
            WhatsNewSection(title: "Tools and System", symbol: "cup.and.saucer", items: [
                WhatsNewItem(symbol: "cup.and.saucer.fill", title: "Keep Awake: Never",
                             text: "Never keeps the Mac and the display awake, even after an update."),
                WhatsNewItem(symbol: "battery.75percent", title: "Devices tile",
                             text: "System shows every connected device's battery on one tile."),
                WhatsNewItem(symbol: "arrow.up.and.down", title: "Toggles scroll while dragging",
                             text: "Hold a tile above or below the rows and the tiles scroll."),
                WhatsNewItem(symbol: "lock.fill", title: "Pinned modules show the lock",
                             text: "Choosing a module set to Pin pins the notch, and the lock turns blue.")
            ]),
            WhatsNewSection(title: "Tray", symbol: "tray", items: [
                WhatsNewItem(symbol: "pencil", title: "Rename like Finder",
                             text: "The file comes to the middle with its whole name; only the name is selected."),
                WhatsNewItem(symbol: "arrow.triangle.2.circlepath", title: "Smoother side strips",
                             text: "Convert opens smoothly, and no green + shows over the strips.")
            ])
        ]),
        WhatsNewRelease(version: "1.32.4", sections: [
            WhatsNewSection(title: "Tray", symbol: "tray", items: [
                WhatsNewItem(symbol: "arrow.triangle.2.circlepath", title: "Convert and AirDrop while dragging",
                             text: "Drag a file: Convert opens on the left, AirDrop on the right; drop it on a format to convert."),
                WhatsNewItem(symbol: "pencil", title: "Rename keeps the extension",
                             text: "Rename edits only the name; the file's extension stays.")
            ]),
            WhatsNewSection(title: "Tools and System", symbol: "timer", items: [
                WhatsNewItem(symbol: "hourglass", title: "Timer in minutes",
                             text: "Set the minutes with the arrows or type them, then Start."),
                WhatsNewItem(symbol: "slider.vertical.3", title: "Mixer tile",
                             text: "A Toggles tile opens only the Mixer, without the player."),
                WhatsNewItem(symbol: "square.grid.2x2", title: "Arrange the System tiles",
                             text: "Drag tiles to reorder them, right-click to hide; the text is sharp now.")
            ]),
            WhatsNewSection(title: "Music", symbol: "music.note", items: [
                WhatsNewItem(symbol: "hand.draw", title: "Swipe the new track away",
                             text: "Swipe up with two fingers on the track's name to hide it; video covers fit their square.")
            ])
        ]),
        WhatsNewRelease(version: "1.32.3", sections: [
            WhatsNewSection(title: "Music", symbol: "music.note", items: [
                WhatsNewItem(symbol: "rectangle.compress.vertical", title: "Smoother track change",
                             text: "The new track's name folds into the notch, then the notch opens again."),
                WhatsNewItem(symbol: "speaker.wave.2", title: "Live volume",
                             text: "The volume changes while you drag; no more bars and lyrics on the cover.")
            ]),
            WhatsNewSection(title: "Files and displays", symbol: "tray", items: [
                WhatsNewItem(symbol: "pencil", title: "Rename in the Tray",
                             text: "Right-click › Rename edits the name in place; Change Extension and Convert To offer more."),
                WhatsNewItem(symbol: "sun.max", title: "Brightness everywhere",
                             text: "A Displays tile in System and the iPad menu set each display's brightness."),
                WhatsNewItem(symbol: "xmark.octagon", title: "Failed deploys clear",
                             text: "A failed deploy's red sign goes away by itself after five minutes.")
            ])
        ]),
        WhatsNewRelease(version: "1.32.2", sections: [
            WhatsNewSection(title: "Music", symbol: "music.note", items: [
                WhatsNewItem(symbol: "wrench.and.screwdriver", title: "Starts again",
                             text: "Wingmate opens normally again with the new music features.")
            ])
        ]),
        WhatsNewRelease(version: "1.32.1", sections: [
            WhatsNewSection(title: "Music", symbol: "music.note", items: [
                WhatsNewItem(symbol: "play.circle", title: "Any player",
                             text: "Music controls Apple Music, browsers and other players too; pick the player in Settings."),
                WhatsNewItem(symbol: "slider.horizontal.3", title: "Mixer",
                             text: "Each app gets its own volume and output, also from under the volume indicator.")
            ]),
            WhatsNewSection(title: "Screen and files", symbol: "viewfinder", items: [
                WhatsNewItem(symbol: "text.viewfinder", title: "Text, QR Code, Color, Watch",
                             text: "New screenshot modes copy text, codes and colours, or watch an area for a change."),
                WhatsNewItem(symbol: "arrow.triangle.2.circlepath", title: "Convert in the Tray",
                             text: "Right-click a file to change its extension or convert it; downloads show their progress."),
                WhatsNewItem(symbol: "link", title: "Clean links",
                             text: "Clean Link takes the tracking parts out of a copied link.")
            ]),
            WhatsNewSection(title: "Mac", symbol: "macwindow", items: [
                WhatsNewItem(symbol: "rectangle.split.2x1", title: "Window snapping",
                             text: "Drag windows to edges and corners, or use your own shortcuts (Settings › Switcher)."),
                WhatsNewItem(symbol: "sun.max", title: "External displays",
                             text: "Brightness and speaker volume keys work on USB-C and DisplayPort monitors."),
                WhatsNewItem(symbol: "terminal", title: "Copilot and Cursor",
                             text: "Their agent sessions show in the Sessions list and can tell you when they finish.")
            ])
        ])
    ]
}
