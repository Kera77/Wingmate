import Foundation

extension WhatsNew {
    /// The test builds after 1.32.0, newest first; merged into one entry at the next public release (spec WN-4).
    static let testBuilds132: [WhatsNewRelease] = [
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
                WhatsNewItem(symbol: "quote.bubble", title: "Lyrics and live bars",
                             text: "Click the cover for the song's lines; small bars on the cover move with the music."),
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
