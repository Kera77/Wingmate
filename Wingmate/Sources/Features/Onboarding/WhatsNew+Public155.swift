import Foundation

extension WhatsNew {
    /// The public 1.55.0 release (spec WN-4).
    static let publicSections1550: [WhatsNewSection] = [
        WhatsNewSection(title: "Changes", symbol: "sparkles", items: [
            WhatsNewItem(symbol: "capsule", title: "Sessions at the round end",
                         text: "With a rounded notch or a pill, the sessions' half circle sits right at the notch's end.")
        ]),
        WhatsNewSection(title: "Fixes", symbol: "wrench.and.screwdriver", items: [
            WhatsNewItem(symbol: "note.text", title: "Notes stay in step with Apple Notes",
                         text: "Closing the notch saves at once, checkboxes too, and what you write in Notes shows here within seconds."),
            WhatsNewItem(symbol: "hare", title: "Lighter deploy pulse",
                         text: "A running deploy's step pulses without redrawing the whole notch.")
        ])
    ]
}
