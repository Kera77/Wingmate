import Foundation

extension WhatsNew {
    /// The test builds after 1.20.0, newest first; merged into one entry at the next public release (spec WN-4).
    static let testBuilds112: [WhatsNewRelease] = [
        WhatsNewRelease(version: "1.20.2", items: [
            WhatsNewItem(symbol: "speaker.wave.2", title: "Sound before recording",
                         text: "Choosing a recording asks under the notch whether to record the Mac's sound and the "
                             + "microphone; both are off by default."),
            WhatsNewItem(symbol: "slider.horizontal.3", title: "Three color stops",
                         text: "The Center menu bar gradient has three knobs: how far each colour reaches and where the middle one stands.")
        ]),
        WhatsNewRelease(version: "1.20.1", items: [
            WhatsNewItem(symbol: "shippingbox", title: "Deploys at the session",
                         text: "A Claude Code session that deploys shows each step and the GitHub build in its row.")
        ])
    ]
}
