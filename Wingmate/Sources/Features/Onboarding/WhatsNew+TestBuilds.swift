import Foundation

extension WhatsNew {
    /// The test builds after 1.33.0, newest first; merged into one entry at the next public release (spec WN-4).
    static let testBuilds133: [WhatsNewRelease] = [
        WhatsNewRelease(version: "1.34.1", sections: [
            WhatsNewSection(title: "Tray", symbol: "tray", items: [
                WhatsNewItem(symbol: "arrow.left.and.right", title: "Side strips close softly",
                             text: "Convert and AirDrop slide back into the panel when the drag ends, just as they opened.")
            ]),
            WhatsNewSection(title: "Google Chat", symbol: "bubble.left.and.bubble.right", items: [
                WhatsNewItem(symbol: "bubble.left.and.text.bubble.right", title: "Opened cards stay",
                             text: "A Google Chat card you open to reply stays with its messages and sender until you answer.")
            ])
        ])
    ]
}
