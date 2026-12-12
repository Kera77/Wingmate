import Foundation

extension WhatsNew {
    /// The public 1.50.0 release (spec WN-4).
    static let publicSections1500: [WhatsNewSection] = [
        WhatsNewSection(title: "New", symbol: "sparkles", items: [
            WhatsNewItem(symbol: "calendar.badge.clock", title: "Notes for your meeting",
                         text: "Open Notes during a meeting and a low row waits with a new note named after it."),
            WhatsNewItem(symbol: "checklist", title: "Checkboxes with Apple Notes",
                         text: "Edit and tick them here or in Notes. Set up once: Settings › Modules › Notes checkboxes."),
            WhatsNewItem(symbol: "folder", title: "A folder for each calendar",
                         text: "Settings › Calendar › Meeting notes sets where each calendar's meeting notes go."),
            WhatsNewItem(symbol: "forward.end", title: "Swipe to change the track",
                         text: "Point at the cover, then swipe left on the player for the next track, right for the previous one."),
            WhatsNewItem(symbol: "music.note", title: "New track beside the notch",
                         text: "Settings › Modules › Music › New track: Pop up, Beside the notch or Off.")
        ]),
        WhatsNewSection(title: "Changes", symbol: "paintbrush", items: [
            WhatsNewItem(symbol: "rectangle.split.2x1", title: "Tidier Notes",
                         text: "As wide as the other modules, with a lower formatting bar; drag the line to resize the list."),
            WhatsNewItem(symbol: "drop.halffull", title: "AI notifications in your design",
                         text: "Claude, ChatGPT and Gemini notifications keep your design, even with black notifications on."),
            WhatsNewItem(symbol: "hand.draw", title: "Longer long swipe",
                         text: "Down (long) on the notch needs twice the swipe, so it no longer opens by accident.")
        ]),
        WhatsNewSection(title: "Fixes", symbol: "wrench.and.screwdriver", items: [
            WhatsNewItem(symbol: "speedometer", title: "Smoother opening",
                         text: "The notch opens without stuttering, most of all on Notes."),
            WhatsNewItem(symbol: "leaf", title: "Lighter on your Mac",
                         text: "Wingmate uses less processor power while Claude Code works and the mouse moves."),
            WhatsNewItem(symbol: "character.cursor.ibeam", title: "Steady pointer in Notes",
                         text: "The text cursor no longer flickers over a note.")
        ])
    ]
}
