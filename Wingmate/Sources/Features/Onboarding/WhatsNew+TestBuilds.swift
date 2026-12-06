import Foundation

extension WhatsNew {
    /// The test builds after 1.26.0, newest first; merged into one entry at the next public release (spec WN-4).
    static let testBuilds112: [WhatsNewRelease] = [
        WhatsNewRelease(version: "1.26.1", items: [
            WhatsNewItem(symbol: "bell.badge", title: "Choose what pops up",
                         text: "Each module's pop-ups can pop up, stay quiet (only listed) or be off, in Settings › Notifications."),
            WhatsNewItem(symbol: "sparkle", title: "Gemini in the AI module",
                         text: "Ask Gemini through Google's Antigravity CLI, with the Google account you signed in with."),
            WhatsNewItem(symbol: "apple.logo", title: "Apple's on-device model",
                         text: "Free and offline: answers on your Mac with Apple Intelligence, nothing leaves it."),
            WhatsNewItem(symbol: "checklist", title: "Only the AIs you use",
                         text: "Settings › General › AI › Services in the AI module hides the services you don't need.")
        ])
    ]
}
