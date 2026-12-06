import Foundation

extension WhatsNew {
    /// 1.27.0: the 1.26.1 and 1.26.2 test builds, Gemini's usage and the Apple fixes in one entry (spec WN-4).
    static let publicSections1270: [WhatsNewSection] = [
        WhatsNewSection(title: "AI", symbol: "sparkle", items: [
            WhatsNewItem(symbol: "sparkle", title: "Gemini in the AI module",
                         text: "Ask Gemini through Google's Antigravity CLI, with the Google account you signed in with."),
            WhatsNewItem(symbol: "apple.intelligence", title: "Apple's on-device model",
                         text: "Free and offline with Apple Intelligence; it now keeps the conversation and says what it cannot see."),
            WhatsNewItem(symbol: "checklist", title: "Only the AIs you use",
                         text: "Settings › General › AI hides the services you don't need and shows only the chosen one's settings.")
        ]),
        WhatsNewSection(title: "Usage", symbol: "gauge.with.dots.needle.50percent", items: [
            WhatsNewItem(symbol: "gauge.with.dots.needle.50percent", title: "Gemini's limits",
                         text: "AI Usage has a Gemini tab, and its weekly limit gets a ring beside the notch while you use it."),
            WhatsNewItem(symbol: "cup.and.saucer", title: "Keep awake waits for Gemini",
                         text: "Until session ends also waits for Gemini sessions to finish.")
        ]),
        WhatsNewSection(title: "Pop-ups", symbol: "bell.badge", items: [
            WhatsNewItem(symbol: "bell.badge", title: "Choose what pops up",
                         text: "Each module's pop-ups can pop up, stay quiet (only listed) or be off, in Settings › Notifications.")
        ])
    ]
}
