import Foundation

extension WhatsNew {
    /// The public 1.69.0 release (spec WN-4).
    static let publicSections1690: [WhatsNewSection] = [
        WhatsNewSection(title: "Better", symbol: "sparkles", items: [
            WhatsNewItem(symbol: "capsule", title: "Smoother opening and closing",
                         text: "The pill's icons glide to their exact places, and long notes no longer hold the opening up."),
            WhatsNewItem(symbol: "cursorarrow", title: "Questions leave you where you are",
                         text: "Pointing at Claude asks or Claude needs you no longer switches apps; click the line to go there."),
            WhatsNewItem(symbol: "rectangle.3.group", title: "Mission Control",
                         text: "The notch and the pill leave at once with the trackpad swipe."),
            WhatsNewItem(symbol: "hourglass", title: "Screen Time on macOS 27",
                         text: "App and website use shows again; categories, pickups and notifications are not available there.")
        ])
    ]
}
