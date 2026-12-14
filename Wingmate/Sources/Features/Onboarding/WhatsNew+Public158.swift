import Foundation

extension WhatsNew {
    /// The public 1.58.0 release (spec WN-4).
    static let publicSections1580: [WhatsNewSection] = [
        WhatsNewSection(title: "Changes", symbol: "paintbrush", items: [
            WhatsNewItem(symbol: "arrow.up.left.and.arrow.down.right", title: "Larger beside the notch",
                         text: "On a MacBook with a tall notch, everything beside it is larger and fills the notch's height.")
        ]),
        WhatsNewSection(title: "Fixes", symbol: "wrench.and.screwdriver", items: [
            WhatsNewItem(symbol: "calendar.badge.exclamationmark", title: "Invitations are not calls",
                         text: "A calendar invitation no longer shows in the notch as an incoming call.")
        ])
    ]
}
