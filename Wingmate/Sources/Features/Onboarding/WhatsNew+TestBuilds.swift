import Foundation

extension WhatsNew {
    /// The test builds after 1.14.0, newest first; merged into one entry at the next public release (spec WN-4).
    static let testBuilds112: [WhatsNewRelease] = [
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
