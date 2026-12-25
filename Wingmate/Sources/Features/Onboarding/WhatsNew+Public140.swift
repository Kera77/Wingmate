import Foundation

extension WhatsNew {
    /// The 1.40 line onwards, newest first: kept here so the main list stays short.
    static let publicReleases140: [WhatsNewRelease] = [
        WhatsNewRelease(version: "1.81.0", sections: publicSections1810),
        WhatsNewRelease(version: "1.80.0", sections: publicSections1800),
        WhatsNewRelease(version: "1.79.0", sections: publicSections1790),
        WhatsNewRelease(version: "1.78.0", sections: publicSections1780),
        WhatsNewRelease(version: "1.77.0", sections: publicSections1770),
        WhatsNewRelease(version: "1.76.0", sections: publicSections1760),
        WhatsNewRelease(version: "1.75.0", sections: publicSections1750),
        WhatsNewRelease(version: "1.74.0", sections: publicSections1740),
        WhatsNewRelease(version: "1.73.0", sections: publicSections1730),
        WhatsNewRelease(version: "1.72.0", sections: publicSections1720),
        WhatsNewRelease(version: "1.71.0", sections: publicSections1710),
        WhatsNewRelease(version: "1.70.0", sections: publicSections1700),
        WhatsNewRelease(version: "1.69.0", sections: publicSections1690),
        WhatsNewRelease(version: "1.68.0", sections: publicSections1680),
        WhatsNewRelease(version: "1.67.0", sections: publicSections1670),
        WhatsNewRelease(version: "1.66.0", sections: publicSections1660),
        WhatsNewRelease(version: "1.65.0", sections: publicSections1650),
        WhatsNewRelease(version: "1.64.0", sections: publicSections1640),
        WhatsNewRelease(version: "1.63.0", sections: publicSections1630),
        WhatsNewRelease(version: "1.62.0", sections: publicSections1620),
        WhatsNewRelease(version: "1.61.0", sections: publicSections1610),
        WhatsNewRelease(version: "1.60.0", sections: publicSections1600),
        WhatsNewRelease(version: "1.59.0", sections: publicSections1590),
        WhatsNewRelease(version: "1.58.0", sections: publicSections1580),
        WhatsNewRelease(version: "1.57.0", sections: publicSections1570),
        WhatsNewRelease(version: "1.56.0", sections: publicSections1560),
        WhatsNewRelease(version: "1.55.0", sections: publicSections1550),
        WhatsNewRelease(version: "1.54.0", sections: publicSections1540),
        WhatsNewRelease(version: "1.53.0", sections: publicSections1530),
        WhatsNewRelease(version: "1.52.0", sections: publicSections1520),
        WhatsNewRelease(version: "1.51.0", sections: publicSections1510),
        WhatsNewRelease(version: "1.50.0", sections: publicSections1500),
        WhatsNewRelease(version: "1.49.0", sections: publicSections1490),
        WhatsNewRelease(version: "1.48.0", sections: publicSections1480),
        WhatsNewRelease(version: "1.47.0", sections: publicSections1470),
        WhatsNewRelease(version: "1.46.0", sections: publicSections1460),
        WhatsNewRelease(version: "1.45.0", sections: publicSections1450),
        WhatsNewRelease(version: "1.44.0", sections: publicSections1440),
        WhatsNewRelease(version: "1.43.0", sections: publicSections1430),
        WhatsNewRelease(version: "1.42.0", sections: publicSections1420),
        WhatsNewRelease(version: "1.41.0", sections: publicSections1410),
        WhatsNewRelease(version: "1.40.0", sections: publicSections1400)
    ]

    /// The public 1.40.0 release (spec WN-4).
    static let publicSections1400: [WhatsNewSection] = [
        WhatsNewSection(title: "New", symbol: "sparkles", items: [
            WhatsNewItem(symbol: "hand.draw", title: "Swipe in a direction, open a module",
                         text: "Set a module for each swipe direction in Settings › Modules; lift your fingers to open it."),
            WhatsNewItem(symbol: "rectangle.roundedtop", title: "Round corners on wide modules",
                         text: "A module wider than the top row gets round top corners.")
        ]),
        WhatsNewSection(title: "Fixes", symbol: "wrench.and.screwdriver", items: [
            WhatsNewItem(symbol: "tray.full", title: "Smoother large Tray",
                         text: "The Tray's large view opens smoothly.")
        ])
    ]

    /// The public 1.41.0 release (spec WN-4).
    static let publicSections1410: [WhatsNewSection] = [
        WhatsNewSection(title: "Changes", symbol: "paintbrush", items: [
            WhatsNewItem(symbol: "circle.dotted", title: "Dotted session line",
                         text: "The AI usage and the sessions beside the notch are joined by a grey dotted line.")
        ]),
        WhatsNewSection(title: "Fixes", symbol: "wrench.and.screwdriver", items: [
            WhatsNewItem(symbol: "lock", title: "Uninstall with a password",
                         text: "The Cleaner removes apps that need your password; the notch stays open meanwhile.")
        ])
    ]

    /// The public 1.42.0 release (spec WN-4).
    static let publicSections1420: [WhatsNewSection] = [
        WhatsNewSection(title: "Fixes", symbol: "wrench.and.screwdriver", items: [
            WhatsNewItem(symbol: "lock", title: "Cleaner asks for your password",
                         text: "Apps that need a password are moved to the Trash after the system's password dialog."),
            WhatsNewItem(symbol: "hand.point.up", title: "Swiped sessions stay away",
                         text: "A running session you swipe away stays away until you give it a new prompt."),
            WhatsNewItem(symbol: "ellipsis", title: "Sessions working again",
                         text: "A session that goes on working by itself shows the working dots instead of a green tick.")
        ])
    ]

    /// The public 1.49.0 release (spec WN-4).
    static let publicSections1490: [WhatsNewSection] = [
        WhatsNewSection(title: "Changes", symbol: "paintbrush", items: [
            WhatsNewItem(symbol: "drop.halffull", title: "Glass drop-downs",
                         text: "AI usage, sessions, meetings, music and notices under the notch have your chosen design."),
            WhatsNewItem(symbol: "rectangle.split.3x1", title: "Glass beside the notch",
                         text: "With Liquid glass, the Wings, small notices, volume and calls are glass too.")
        ])
    ]

    /// The public 1.46.0 release (spec WN-4).
    static let publicSections1460: [WhatsNewSection] = [
        WhatsNewSection(title: "Changes", symbol: "paintbrush", items: [
            WhatsNewItem(symbol: "bell.badge", title: "Notifications wait for you",
                         text: "A new notification no longer covers the drop-down under the pointer; it shows once you move away."),
            WhatsNewItem(symbol: "circle.dotted", title: "Clearer session frames",
                         text: "Stronger dots between the AI usage and the sessions, and a little room between sessions.")
        ]),
        WhatsNewSection(title: "Fixes", symbol: "wrench.and.screwdriver", items: [
            WhatsNewItem(symbol: "terminal", title: "Only your project's sessions",
                         text: "The first hover over a project's ring no longer flashes the other project's sessions."),
            WhatsNewItem(symbol: "bubble.left.and.bubble.right", title: "Teams behind other windows",
                         text: "The Teams app is read even while another window covers it.")
        ])
    ]

    /// The public 1.45.0 release (spec WN-4).
    static let publicSections1450: [WhatsNewSection] = [
        WhatsNewSection(title: "New", symbol: "sparkles", items: [
            WhatsNewItem(symbol: "doc.zipper", title: "Zips in the Tray",
                         text: "Double-click a zip: it is unzipped beside it, no Finder window, and the Tray steps into it."),
            WhatsNewItem(symbol: "lock", title: "Password zips",
                         text: "A zip with a password asks for it in the usual macOS password window.")
        ]),
        WhatsNewSection(title: "Changes", symbol: "paintbrush", items: [
            WhatsNewItem(symbol: "plus.circle", title: "New task on top",
                         text: "New task is always a list's first row; its day and time pickers fit smoothly."),
            WhatsNewItem(symbol: "folder", title: "Folders in the large Tray",
                         text: "A folder double-clicked in the small Tray opens in the large view, not the Finder.")
        ])
    ]

    /// The public 1.44.0 release (spec WN-4).
    static let publicSections1440: [WhatsNewSection] = [
        WhatsNewSection(title: "New", symbol: "sparkles", items: [
            WhatsNewItem(symbol: "arrow.down.to.line", title: "A long swipe down",
                         text: "Settings › Modules › Swipe directions › Down (long): a longer swipe down opens its own module.")
        ]),
        WhatsNewSection(title: "Changes", symbol: "paintbrush", items: [
            WhatsNewItem(symbol: "hand.draw", title: "One module, no icons",
                         text: "A swipe direction with only one module opens it at once, without the icons.")
        ]),
        WhatsNewSection(title: "Fixes", symbol: "wrench.and.screwdriver", items: [
            WhatsNewItem(symbol: "bubble.left.and.bubble.right", title: "Google Chat stays open",
                         text: "After sending from a Google Chat card you can keep writing, as with Beeper.")
        ])
    ]

    /// The public 1.43.0 release (spec WN-4).
    static let publicSections1430: [WhatsNewSection] = [
        WhatsNewSection(title: "New", symbol: "sparkles", items: [
            WhatsNewItem(symbol: "bolt.horizontal.circle.fill", title: "Automations",
                         text: "Settings › Automations: when a time comes, an app opens, the charger or a display changes or a meeting "
                            + "starts, turn on a Focus, run a shortcut, open a module or an app. The lightning button switches them."),
            WhatsNewItem(symbol: "hand.draw", title: "A third module sideways",
                         text: "Left and right, a longest swipe can open its own module; back at the start nothing is picked.")
        ]),
        WhatsNewSection(title: "Changes", symbol: "paintbrush", items: [
            WhatsNewItem(symbol: "circle.grid.2x1", title: "Cleaner swipe icons",
                         text: "The swipe icons beside the notch are grey without a backdrop; the picked one turns white.")
        ]),
        WhatsNewSection(title: "Fixes", symbol: "wrench.and.screwdriver", items: [
            WhatsNewItem(symbol: "envelope.badge", title: "Exact Gmail count",
                         text: "The Gmail badge counts unread conversations, as Gmail does."),
            WhatsNewItem(symbol: "circle.dotted", title: "Clearer session dots",
                         text: "The dots between the AI usage and the sessions are as easy to see as the lines.")
        ])
    ]

    /// The public 1.47.0 release (spec WN-4).
    static let publicSections1480: [WhatsNewSection] = [
        WhatsNewSection(title: "Fixed", symbol: "wrench.and.screwdriver", items: [
            WhatsNewItem(symbol: "person.crop.circle.badge.checkmark", title: "One account, shown once",
                         text: "AI usage: the same Claude account signed in again is listed once; earlier copies are merged.")
        ])
    ]

    static let publicSections1470: [WhatsNewSection] = [
        WhatsNewSection(title: "New", symbol: "sparkles", items: [
            WhatsNewItem(symbol: "capsule", title: "Glass pill",
                         text: "With Liquid glass on an external display, Glass pill in Appearance turns the resting pill into glass."),
            WhatsNewItem(symbol: "display", title: "A design for external displays",
                         text: "Settings › Automations: displays without a notch can have their own design."),
            WhatsNewItem(symbol: "folder.badge.plus", title: "Save to Folder",
                         text: "Notes: save the Scratchpad as a new note in a folder you pick; its first line is a title."),
            WhatsNewItem(symbol: "list.bullet.rectangle", title: "Tray list with columns",
                         text: "The large Tray sorts by name, size, kind or date, opens folders in place and has your Finder Favourites.")
        ]),
        WhatsNewSection(title: "Changes", symbol: "paintbrush", items: [
            WhatsNewItem(symbol: "circle.dotted", title: "Dotted session frames",
                         text: "Session frames are joined by dots, and the long swipe down needs a longer swipe.")
        ]),
        WhatsNewSection(title: "Fixes", symbol: "wrench.and.screwdriver", items: [
            WhatsNewItem(symbol: "rectangle.tophalf.filled", title: "Black over glass on the pill",
                         text: "The line between black and glass sits on the menu bar's line."),
            WhatsNewItem(symbol: "note.text", title: "Notes stay in step",
                         text: "A note deleted in Notes leaves Wingmate too; copied images stay in the clipboard history.")
        ])
    ]
}
