import Foundation

extension WhatsNew {
    /// The public 1.64.0 release (spec WN-4).
    static let publicSections1640: [WhatsNewSection] = [
        WhatsNewSection(title: "Changes", symbol: "paintbrush", items: [
            WhatsNewItem(symbol: "arrow.left.and.right", title: "The color moves with the notch",
                         text: "Follow the notch reaches to the notch's edges with everything beside it, and grows and shrinks with it.",
                         settings: .menuBar),
            WhatsNewItem(symbol: "calendar", title: "Meeting countdown at the edge",
                         text: "On a rounded notch the last countdown sits right at the round end, like a deploy.")
        ])
    ]
}
