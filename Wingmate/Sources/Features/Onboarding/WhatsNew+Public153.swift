import Foundation

extension WhatsNew {
    /// The public 1.53.0 release (spec WN-4).
    static let publicSections1530: [WhatsNewSection] = [
        WhatsNewSection(title: "Changes", symbol: "paintbrush", items: [
            WhatsNewItem(symbol: "capsule.righthalf.filled", title: "Sessions behind the AI usage",
                         text: "Each session is a half circle coming out from behind the usage; dots show only a deploy's steps.")
        ])
    ]
}
