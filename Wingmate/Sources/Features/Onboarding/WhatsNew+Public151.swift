import Foundation

extension WhatsNew {
    /// The public 1.51.0 release (spec WN-4).
    static let publicSections1510: [WhatsNewSection] = [
        WhatsNewSection(title: "New", symbol: "sparkles", items: [
            WhatsNewItem(symbol: "square.and.pencil", title: "Edit notes from Apple Notes",
                         text: "Notes with lists, links and underlined text can be edited here too, without a shortcut."),
            WhatsNewItem(symbol: "drop", title: "Glass beside the notch",
                         text: "With Liquid glass, what stands beside the notch is glass as well.")
        ]),
        WhatsNewSection(title: "Changes", symbol: "paintbrush", items: [
            WhatsNewItem(symbol: "drop.halffull", title: "Glass under the menu bar",
                         text: "In the glass designs all drop-downs and menu bar panels are glass; the menu bar row stays black."),
            WhatsNewItem(symbol: "checklist", title: "Quieter checkboxes",
                         text: "The checkbox shortcut runs only when a note with checkboxes is saved.")
        ]),
        WhatsNewSection(title: "Fixes", symbol: "wrench.and.screwdriver", items: [
            WhatsNewItem(symbol: "macwindow.on.rectangle", title: "Smooth window switcher",
                         text: "It no longer stutters the first time it opens, and the glass notch keeps its frame when it closes.")
        ])
    ]
}
