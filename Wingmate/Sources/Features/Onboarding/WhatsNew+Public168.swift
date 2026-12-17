import Foundation

extension WhatsNew {
    /// The public 1.68.0 release (spec WN-4).
    static let publicSections1680: [WhatsNewSection] = [
        WhatsNewSection(title: "New", symbol: "sparkles", items: [
            WhatsNewItem(symbol: "magnifyingglass", title: "Search",
                         text: "One field finds apps, settings, files, copied texts, notes and more; give it a shortcut.",
                         settings: .features),
            WhatsNewItem(symbol: "hourglass", title: "Screen Time",
                         text: "A tab of System shows the time spent in apps and on websites, with pickups and notifications."),
            WhatsNewItem(symbol: "waveform", title: "Monochrome music player",
                         text: "Moving bars instead of the cover, and a progress line in the glass's tint.",
                         settings: .appearance)
        ])
    ]
}
