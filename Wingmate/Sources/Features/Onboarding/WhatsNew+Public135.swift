import Foundation

extension WhatsNew {
    /// 1.35.0: Reminders sort and Completed per column, one brightness slider, and the 1.34.1 test build (spec WN-4).
    static let publicSections1350: [WhatsNewSection] = [
        WhatsNewSection(title: "Reminders", symbol: "checklist", items: [
            WhatsNewItem(symbol: "arrow.up.arrow.down", title: "Sort each column",
                         text: "Both columns keep their own sort."),
            WhatsNewItem(symbol: "checkmark.circle", title: "Completed at the bottom",
                         text: "Open Completed under a column to see what you finished in the last days and reopen it with a click.")
        ]),
        WhatsNewSection(title: "System", symbol: "sun.max", items: [
            WhatsNewItem(symbol: "slider.horizontal.3", title: "All Displays",
                         text: "One slider sets every display's brightness at once, in the Displays tile and the iPad menu."),
            WhatsNewItem(symbol: "cup.and.saucer.fill", title: "Keep Awake length",
                         text: "Without a countdown, hovering the cup beside the notch shows the length you picked.")
        ]),
        WhatsNewSection(title: "Tray and Google Chat", symbol: "tray", items: [
            WhatsNewItem(symbol: "arrow.left.and.right", title: "Side strips close softly",
                         text: "Convert and AirDrop slide back into the panel when the drag ends, just as they opened."),
            WhatsNewItem(symbol: "bubble.left.and.text.bubble.right", title: "Opened cards stay",
                         text: "A Google Chat card you open to reply stays with its messages and sender until you answer.")
        ])
    ]
}
