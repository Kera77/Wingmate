import Foundation

extension WhatsNew {
    /// 1.21.0: what the test builds 1.20.1…1.20.2 brought.
    static let publicSections1210: [WhatsNewSection] = [
        WhatsNewSection(title: "Screen recording", symbol: "record.circle", items: [
            WhatsNewItem(symbol: "speaker.wave.2", title: "Sound before recording",
                         text: "Choosing a recording asks under the notch whether to record the Mac's sound and the "
                             + "microphone; both are off by default.")
        ]),
        WhatsNewSection(title: "Menu bar and Claude Code", symbol: "paintpalette", items: [
            WhatsNewItem(symbol: "slider.horizontal.3", title: "Three color stops",
                         text: "The Center menu bar gradient has three knobs: how far each colour reaches "
                             + "and where the middle one stands."),
            WhatsNewItem(symbol: "shippingbox", title: "Deploys at the session",
                         text: "A Claude Code session that deploys shows each step and the GitHub build in its row.")
        ])
    ]
}
