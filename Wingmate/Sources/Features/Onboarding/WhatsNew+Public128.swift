import Foundation

extension WhatsNew {
    /// 1.28.0: the 1.27.1–1.27.3 test builds in one entry (spec WN-4).
    static let publicSections1280: [WhatsNewSection] = [
        WhatsNewSection(title: "Look", symbol: "sparkles", items: [
            WhatsNewItem(symbol: "sparkles", title: "Finishing touches",
                         text: "A soft glow under the split line, springy buttons, hairline lists and crossfades between modules."),
            WhatsNewItem(symbol: "rectangle.split.1x2", title: "Softer split line",
                         text: "Black over glass draws a gentler line between the black and the glass."),
            WhatsNewItem(symbol: "switch.2", title: "Hover on toggles",
                         text: "Every tile on the Toggles page lights up under the pointer; tiles that are on turn a brighter blue.")
        ]),
        WhatsNewSection(title: "Usage", symbol: "gauge.with.dots.needle.50percent", items: [
            WhatsNewItem(symbol: "gauge.with.dots.needle.50percent", title: "Honest usage label",
                         text: "Before a session starts, the ring beside the notch shows its real share instead of \"Usage high\".")
        ])
    ]
}
