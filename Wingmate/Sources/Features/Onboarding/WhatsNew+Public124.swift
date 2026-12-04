import Foundation

extension WhatsNew {
    /// 1.24.0: what the test build 1.23.1 brought, and the changes released with it.
    static let publicSections1240: [WhatsNewSection] = [
        WhatsNewSection(title: "Notch and modules", symbol: "rectangle.topthird.inset.filled", items: [
            WhatsNewItem(symbol: "eyedropper", title: "Pick colours in peace",
                         text: "The screenshot editor stays open while its colour panel is open."),
            WhatsNewItem(symbol: "gauge.with.dots.needle.50percent", title: "Stats in full",
                         text: "The IP address and the disk's read and write speeds always fit; Clean is under them."),
            WhatsNewItem(symbol: "checklist", title: "Calmer task details",
                         text: "Opening a task's date no longer darkens the notch for a moment."),
            WhatsNewItem(symbol: "cursorarrow.rays", title: "Tidier hover",
                         text: "Hover highlights stay inside their own button or box.")
        ]),
        WhatsNewSection(title: "Calls, messages and more", symbol: "phone.fill", items: [
            WhatsNewItem(symbol: "phone.fill", title: "Calls beside the notch",
                         text: "The caller is on the left of the notch, the three buttons are on the right."),
            WhatsNewItem(symbol: "apple.terminal", title: "Terminal types at once",
                         text: "No click needed, and it closes like every other module or with a swipe up."),
            WhatsNewItem(symbol: "sun.max.fill", title: "Brightness on the trackpad",
                         text: "The right edge sets the brightness also after Wingmate started with the lid closed."),
            WhatsNewItem(symbol: "bubble.left.fill", title: "Google Chat goes back to Home",
                         text: "After you read a message in the notch, new ones in that chat still show as unread."),
            WhatsNewItem(symbol: "envelope.fill", title: "Mail without Gmail",
                         text: "Mail's badge leaves Gmail's messages to Gmail's own badge.")
        ])
    ]
}
