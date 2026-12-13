import Foundation

extension WhatsNew {
    /// The public 1.57.0 release (spec WN-4).
    static let publicSections1570: [WhatsNewSection] = [
        WhatsNewSection(title: "New", symbol: "sparkles", items: [
            WhatsNewItem(symbol: "capsule", title: "Raised pill switch",
                         text: "Turn Raised pill off in Appearance for the flat pill of before.")
        ]),
        WhatsNewSection(title: "Fixes", symbol: "wrench.and.screwdriver", items: [
            WhatsNewItem(symbol: "circle.dashed", title: "Smoother pill",
                         text: "On a display that is not Retina, the raised pill's rounded ends no longer look jagged."),
            WhatsNewItem(symbol: "arrow.left.and.right", title: "Even spacing",
                         text: "Every item beside the notch has the same space around it, as the badges do.")
        ])
    ]
}
