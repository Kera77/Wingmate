import Foundation

extension WhatsNew {
    /// The public 1.63.0 release (spec WN-4).
    static let publicSections1630: [WhatsNewSection] = [
        WhatsNewSection(title: "Changes", symbol: "paintbrush", items: [
            WhatsNewItem(symbol: "text.bubble", title: "Claude's whole request",
                         text: "Claude asks and Claude needs you drop down with the full command, path or question, "
                            + "the buttons under it, beside the notch too."),
            WhatsNewItem(symbol: "drop.halffull", title: "Liquid glass in the menu bar's color",
                         text: "Now under Appearance: the glass takes the menu bar's colors, leaving out the blacks.",
                         settings: .appearance),
            WhatsNewItem(symbol: "arrow.left.and.right", title: "Short fade beside the notch",
                         text: "Follow the notch fades the middle color out just past the notch's edges.",
                         settings: .menuBar),
            WhatsNewItem(symbol: "hand.point.up.left", title: "Opens where you point",
                         text: "The notch opens from where the pointer touched it, not always from its middle."),
            WhatsNewItem(symbol: "doc.on.doc", title: "Agents' files in Sessions",
                         text: "The Sessions list shows each session's unsaved files, orange when two sessions changed the same one.")
        ]),
        WhatsNewSection(title: "Fixes", symbol: "wrench.and.screwdriver", items: [
            WhatsNewItem(symbol: "rectangle.3.group", title: "Spencer keeps every display",
                         text: "A layout is restored or updated only with all its displays connected, so none goes missing from it."),
            WhatsNewItem(symbol: "speaker.wave.2", title: "Device notices go away",
                         text: "A notice such as Sound now plays here no longer stays on the notch for good."),
            WhatsNewItem(symbol: "person.crop.circle", title: "No Contacts prompt during a call",
                         text: "Looking up the caller never asks for Contacts by itself; grant it in Settings › Permissions.")
        ])
    ]
}
