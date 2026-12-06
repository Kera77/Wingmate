import Foundation

extension WhatsNew {
    /// The test builds after 1.27.0, newest first; merged into one entry at the next public release (spec WN-4).
    static let testBuilds128: [WhatsNewRelease] = [
        WhatsNewRelease(version: "1.27.1", items: [
            WhatsNewItem(symbol: "drop", title: "Liquid glass style",
                         text: "Settings › Appearance › Style: Apple's glass all over, with glass buttons that answer the pointer."),
            WhatsNewItem(symbol: "slider.horizontal.3", title: "Clear or tinted",
                         text: "One slider takes the glass from clear to tinted, like the Mac's own setting."),
            WhatsNewItem(symbol: "paintpalette", title: "Wingmate style stays",
                         text: "The designs so far are under Wingmate; their Liquid glass is now called Glass.")
        ])
    ]
}
