import Foundation

extension WhatsNew {
    /// 1.38.0: New task on top, a steady iPad menu, calls during meetings (spec WN-4).
    static let publicSections1380: [WhatsNewSection] = [
        WhatsNewSection(title: "Fixes", symbol: "wrench.and.screwdriver", items: [
            WhatsNewItem(symbol: "plus.circle", title: "New task on top",
                         text: "New task from the tasks drop-down is the list's first row, ready to type; Enter sorts it in and unpins."),
            WhatsNewItem(symbol: "ipad.landscape", title: "Steady iPad menu",
                         text: "The iPad button's menu stays right below the button."),
            WhatsNewItem(symbol: "phone", title: "Calls during meetings",
                         text: "A notification that came during a call works as usual once the call is over.")
        ])
    ]
}
