import Foundation

extension WhatsNew {
    /// The test builds after 1.28.0, newest first; merged into one entry at the next public release (spec WN-4).
    static let testBuilds129: [WhatsNewRelease] = [
        WhatsNewRelease(version: "1.28.1", items: [
            WhatsNewItem(symbol: "bell.badge", title: "Notifications wait on the notch",
                         text: "With notices beside the notch, a new one waits while the pointer is on the notch."),
            WhatsNewItem(symbol: "video.fill", title: "Compact Join",
                         text: "Where \"Join\" does not fit, the button shows only the camera.")
        ])
    ]
}
