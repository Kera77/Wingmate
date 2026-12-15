import Foundation

extension WhatsNew {
    /// The public 1.65.0 release (spec WN-4).
    static let publicSections1650: [WhatsNewSection] = [
        WhatsNewSection(title: "Changes", symbol: "sparkles", items: [
            WhatsNewItem(symbol: "checklist", title: "Every open task on hover",
                         text: "Hover the tasks counter to see all your open reminders, the nearest due first."),
            WhatsNewItem(symbol: "paintbrush", title: "A longer, softer gradient",
                         text: "Follow the notch starts the menu bar's gradient behind the notch and lets it run out to the sides.",
                         settings: .menuBar),
            WhatsNewItem(symbol: "capsule", title: "Still when you switch Spaces",
                         text: "On a display without a notch nothing moves any more when you switch Spaces.")
        ])
    ]
}
