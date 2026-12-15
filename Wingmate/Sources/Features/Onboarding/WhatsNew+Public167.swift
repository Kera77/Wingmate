import Foundation

extension WhatsNew {
    /// The public 1.67.0 release (spec WN-4).
    static let publicSections1670: [WhatsNewSection] = [
        WhatsNewSection(title: "Changes", symbol: "wand.and.stars", items: [
            WhatsNewItem(symbol: "music.note", title: "The song at the left end",
                         text: "It stands at the notch's far left in a capsule like the AI usage's; its outline shows progress."),
            WhatsNewItem(symbol: "capsule", title: "Modules in the pill step forward",
                         text: "Faint at rest, they light up when you point at them, while the pill's ends step back.",
                         settings: .appearance),
            WhatsNewItem(symbol: "paintbrush", title: "Steadier Follow the notch",
                         text: "The menu bar gradient reaches equally far from the notch, whether it is empty, has icons or is open.",
                         settings: .menuBar)
        ]),
        WhatsNewSection(title: "Fixes", symbol: "wrench.and.screwdriver", items: [
            WhatsNewItem(symbol: "rectangle.on.rectangle", title: "Sharp switchers",
                         text: "The highlighted window or module stays sharp when it grows."),
            WhatsNewItem(symbol: "circle.lefthalf.filled", title: "Even pill corners",
                         text: "The glass pill's corners no longer turn lighter while you switch Spaces.")
        ])
    ]
}
