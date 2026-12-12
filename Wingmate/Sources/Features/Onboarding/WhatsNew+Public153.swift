import Foundation

extension WhatsNew {
    /// The public 1.53.0 release (spec WN-4).
    static let publicSections1530: [WhatsNewSection] = [
        WhatsNewSection(title: "New", symbol: "star", items: [
            WhatsNewItem(symbol: "star.fill", title: "Favorite notes",
                         text: "Right-click a note › Add to Favorites: it stays on top of Notes and on the Home's new Favorite notes tile.")
        ]),
        WhatsNewSection(title: "Changes", symbol: "paintbrush", items: [
            WhatsNewItem(symbol: "capsule.righthalf.filled", title: "Sessions behind the AI usage",
                         text: "Each session is a half circle coming out from behind the usage; dots show only a deploy's steps."),
            WhatsNewItem(symbol: "checklist", title: "Larger icons on the right",
                         text: "The icons right of the notch are as large as the app badges on the left.")
        ]),
        WhatsNewSection(title: "Fixes", symbol: "wrench.and.screwdriver", items: [
            WhatsNewItem(symbol: "key", title: "No more password after updates",
                         text: "macOS asks for the keychain at most once more for an added Claude account, not after every update.")
        ])
    ]
}
