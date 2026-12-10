import Foundation

extension WhatsNew {
    /// 1.38.0: page links with copies, the Tray's folder browser, one ring per project, New task on top, fixes (spec WN-4).
    static let publicSections1380: [WhatsNewSection] = [
        WhatsNewSection(title: "New", symbol: "sparkles", items: [
            WhatsNewItem(symbol: "link", title: "Page link with your copy",
                         text: "On sites you list in Settings › Clipboard, the page's link goes into the history under your first copy."),
            WhatsNewItem(symbol: "circle.circle", title: "One ring per project",
                         text: "Claude Code sessions of one project share a ring; hovering it shows only that project."),
            WhatsNewItem(symbol: "arrow.up.left.and.arrow.down.right", title: "Browse folders in the Tray",
                         text: "The Tray's enlarge button opens a small Finder: favourites, back and forward, search and sorting.")
        ]),
        WhatsNewSection(title: "Fixes", symbol: "wrench.and.screwdriver", items: [
            WhatsNewItem(symbol: "plus.circle", title: "New task on top",
                         text: "New task from the tasks drop-down is the list's first row, ready to type; Enter sorts it in and unpins."),
            WhatsNewItem(symbol: "ipad.landscape", title: "Steady iPad menu",
                         text: "The iPad button's menu stays right below the button."),
            WhatsNewItem(symbol: "phone", title: "Calls during meetings",
                         text: "A notification that came during a call works as usual once the call is over."),
            WhatsNewItem(symbol: "hand.draw", title: "No X on pop-ups",
                         text: "Notifications and notices beside or under the notch go with a two-finger swipe up."),
            WhatsNewItem(symbol: "plus.viewfinder", title: "Cross right away",
                         text: "Picking an area or a window for a screenshot shows the cross from the start."),
            WhatsNewItem(symbol: "hand.point.up", title: "Sessions only on hover",
                         text: "A new Claude Code session no longer drops the sessions down by itself."),
            WhatsNewItem(symbol: "arrow.up", title: "Swipe sessions away in a row",
                         text: "After swiping one session away, the next drops down at once, ready to swipe.")
        ])
    ]
}
