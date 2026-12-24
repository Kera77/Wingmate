import Foundation

extension WhatsNew {
    /// The public 1.79.0 release (spec WN-4).
    static let publicSections1790: [WhatsNewSection] = [
        WhatsNewSection(title: "Notch", symbol: "rectangle.topthird.inset.filled", items: [
            WhatsNewItem(symbol: "macbook", title: "Fits MacBooks without a notch",
                         text: "Everything beside the closed notch fits their thinner menu bar, also as a pill.")
        ])
    ]

    /// The public 1.78.0 release (spec WN-4).
    static let publicSections1780: [WhatsNewSection] = [
        WhatsNewSection(title: "Tray", symbol: "tray", items: [
            WhatsNewItem(symbol: "macwindow.on.rectangle", title: "Open several files at once",
                         text: "⌘-click the files, then double-click any of them: they all open."),
            WhatsNewItem(symbol: "square.stack.3d.up", title: "Drag and preview them together",
                         text: "Dragging one picked file takes them all; Space shows them all, step with the arrows."),
            WhatsNewItem(symbol: "doc.on.clipboard", title: "Copy, paste and undo",
                         text: "⌘C and ⌘V copy files to and from the Finder, ⌘⌫ deletes them and ⌘Z brings them back."),
            WhatsNewItem(symbol: "contextualmenu.and.cursorarrow", title: "More on a right click",
                         text: "Open With, Copy Path, Duplicate, Compress and Share, and New Folder with Selection in the large Tray.")
        ])
    ]

    /// The public 1.77.0 release (spec WN-4).
    static let publicSections1770: [WhatsNewSection] = [
        WhatsNewSection(title: "Tray", symbol: "tray", items: [
            WhatsNewItem(symbol: "checkmark.circle", title: "Delete several files at once",
                         text: "⌘-click files in the Tray (⇧-click for a range, ⌘A for all), then press ⌫ or use the bar below."),
            WhatsNewItem(symbol: "trash", title: "Drag a file to delete it",
                         text: "While you drag a file in the Tray, let go on the strip at the bottom to delete it."),
            WhatsNewItem(symbol: "sidebar.right", title: "Convert and AirDrop in the large Tray",
                         text: "Drag a file there and both show on the right, under each other."),
            WhatsNewItem(symbol: "arrow.left.and.right", title: "Only one side opens",
                         text: "Dragging a file out opens only the side it is over: Convert or AirDrop.")
        ])
    ]

    /// The public 1.76.0 release (spec WN-4).
    static let publicSections1760: [WhatsNewSection] = [
        WhatsNewSection(title: "AI", symbol: "sparkles", items: [
            WhatsNewItem(symbol: "arrow.triangle.2.circlepath", title: "Always the newest Claude models",
                         text: "Opus 5.6 and every later model show in the AI module by themselves."),
            WhatsNewItem(symbol: "person.crop.circle", title: "Choose the Claude account",
                         text: "With several accounts, pick in the AI module's header which one answers."),
            WhatsNewItem(symbol: "info.circle", title: "Wingmate Help knows every setting",
                         text: "Ask what any setting does and where it is.")
        ])
    ]

    /// The public 1.75.0 release (spec WN-4).
    static let publicSections1750: [WhatsNewSection] = [
        WhatsNewSection(title: "Changed", symbol: "arrow.triangle.2.circlepath", items: [
            WhatsNewItem(symbol: "bubble.left.and.text.bubble.right", title: "AI usage while you chat",
                         text: "Claude's usage also shows beside the notch while you chat in the Claude app or on claude.ai.")
        ])
    ]

    /// The public 1.74.0 release (spec WN-4).
    static let publicSections1740: [WhatsNewSection] = [
        WhatsNewSection(title: "Fixed", symbol: "wrench.and.screwdriver", items: [
            WhatsNewItem(symbol: "eye.slash", title: "Everything left of the hiding space hides",
                         text: "Also icons you ⌘-drag beside it while it is closed, and icons of new apps.")
        ])
    ]

    /// The public 1.73.0 release (spec WN-4).
    static let publicSections1730: [WhatsNewSection] = [
        WhatsNewSection(title: "Fixed", symbol: "wrench.and.screwdriver", items: [
            WhatsNewItem(symbol: "eye.slash", title: "Hiding space hides every icon",
                         text: "The icon right behind it no longer stays in the menu bar when it closes.")
        ])
    ]

    /// The public 1.72.0 release (spec WN-4).
    static let publicSections1720: [WhatsNewSection] = [
        WhatsNewSection(title: "Fixed", symbol: "wrench.and.screwdriver", items: [
            WhatsNewItem(symbol: "eye.slash", title: "Hiding space works again",
                         text: "Icons ⌘-dragged behind it stay hidden while it is closed."),
            WhatsNewItem(symbol: "cursorarrow", title: "No stuttering pointer",
                         text: "Over selectable text in other apps the pointer keeps its shape.")
        ])
    ]

    /// The public 1.71.0 release (spec WN-4).
    static let publicSections1710: [WhatsNewSection] = [
        WhatsNewSection(title: "Menu bar", symbol: "menubar.rectangle", items: [
            WhatsNewItem(symbol: "eye.slash", title: "Hide menu bar icons",
                         text: "Add a hiding space in Settings › Menu bar, ⌘-drag icons to its left, and click it to hide or show them.")
        ]),
        WhatsNewSection(title: "Notch", symbol: "rectangle.topthird.inset.filled", items: [
            WhatsNewItem(symbol: "gauge.with.needle", title: "AI usage at the edge",
                         text: "Alone beside a rounded notch, it sits as close to the edge as the music.")
        ]),
        WhatsNewSection(title: "Fixed", symbol: "wrench.and.screwdriver", items: [
            WhatsNewItem(symbol: "cursorarrow", title: "No flickering pointer",
                         text: "Over text fields and links in other apps the pointer keeps its shape.")
        ])
    ]

    /// The public 1.70.0 release (spec WN-4).
    static let publicSections1700: [WhatsNewSection] = [
        WhatsNewSection(title: "Fixed", symbol: "wrench.and.screwdriver", items: [
            WhatsNewItem(symbol: "menubar.rectangle", title: "Menu bar color stays as you set it",
                         text: "Clicking into a text field no longer changes a color picked with Custom….")
        ])
    ]
}
