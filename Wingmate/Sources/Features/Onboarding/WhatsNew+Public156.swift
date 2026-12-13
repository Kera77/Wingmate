import Foundation

extension WhatsNew {
    /// The public 1.56.0 release (spec WN-4).
    static let publicSections1560: [WhatsNewSection] = [
        WhatsNewSection(title: "Changes", symbol: "sparkles", items: [
            WhatsNewItem(symbol: "capsule", title: "A raised pill",
                         text: "On a display without a notch, the pill has the open panel's soft rim and a faint shadow.")
        ]),
        WhatsNewSection(title: "Fixes", symbol: "wrench.and.screwdriver", items: [
            WhatsNewItem(symbol: "hare", title: "Smooth notch",
                         text: "Opening, closing, switching modules and scrolling no longer stall, also with a custom pointer colour.")
        ])
    ]
}
