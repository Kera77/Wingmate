import Foundation

extension WhatsNew {
    /// The test builds after 1.27.0, newest first; merged into one entry at the next public release (spec WN-4).
    static let testBuilds128: [WhatsNewRelease] = [
        WhatsNewRelease(version: "1.27.3", items: [
            WhatsNewItem(symbol: "sparkles", title: "Design refinements",
                         text: "Settings › Appearance: a trial switch for softer edges, springy buttons, hairline lists and crossfades.")
        ]),
        WhatsNewRelease(version: "1.27.2", items: [
            WhatsNewItem(symbol: "paintpalette", title: "Back to the Wingmate designs",
                         text: "The separate Liquid glass style is gone; the designs are as before, Liquid glass included."),
            WhatsNewItem(symbol: "rectangle.split.1x2", title: "Softer split line",
                         text: "Black over glass draws a gentler line between the black and the glass."),
            WhatsNewItem(symbol: "switch.2", title: "Hover on toggles",
                         text: "Every tile on the Toggles page lights up under the pointer.")
        ]),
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
