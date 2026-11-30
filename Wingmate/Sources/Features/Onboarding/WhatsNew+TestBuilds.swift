import Foundation

extension WhatsNew {
    /// The test builds after 1.14.0, newest first; merged into one entry at the next public release (spec WN-4).
    static let testBuilds112: [WhatsNewRelease] = [
        WhatsNewRelease(version: "1.14.3", items: [
            WhatsNewItem(symbol: "menubar.rectangle", title: "Menu bar stays clear",
                         text: "If something beside the notch would cover the menu bar, a short white line stands there; hover it."),
            WhatsNewItem(symbol: "macwindow", title: "Editor window like macOS",
                         text: "The editor's window has its tools as the title bar and a clear colour ring that shows the colour."),
            WhatsNewItem(symbol: "hand.draw", title: "Swipes at once",
                         text: "The window switcher reacts at once to the first swipe, even after a long break.")
        ]),
        WhatsNewRelease(version: "1.14.2", items: [
            WhatsNewItem(symbol: "paintpalette", title: "One natural green",
                         text: "Join, Start and Answer share one calmer leaf green that keeps their white text readable."),
            WhatsNewItem(symbol: "gauge.with.needle", title: "Weekly limit on hover",
                         text: "Hovering the session ring beside the notch shows your weekly limit too."),
            WhatsNewItem(symbol: "camera.viewfinder", title: "Open the shot with a click",
                         text: "Click the shot under the notch or swipe it down to edit it; swipe up to put it away.")
        ]),
        WhatsNewRelease(version: "1.14.1", items: [
            WhatsNewItem(symbol: "sum", title: "Calculator sums by itself",
                         text: "Lines in a row get their green Σ on the empty line below; +20 goes on from the line above, ans reuses it."),
            WhatsNewItem(symbol: "eye", title: "Results on glass",
                         text: "With Liquid glass the results and sums are lighter, so they stand out from the glass."),
            WhatsNewItem(symbol: "eye.slash", title: "Blur and Redact",
                         text: "Blur hides anything for good; Redact finds e-mails, phone and card numbers on the shot and blurs them."),
            WhatsNewItem(symbol: "plus.magnifyingglass", title: "Magnifier and any colour",
                         text: "A round loupe enlarges a detail; More Colours… picks any colour and the last five stay at hand."),
            WhatsNewItem(symbol: "macwindow", title: "Editor in a window",
                         text: "Settings › Screenshots can open the editor in a window you move to any display, one per shot.")
        ])
    ]
}
