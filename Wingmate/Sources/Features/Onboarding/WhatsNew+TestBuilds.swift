import Foundation

extension WhatsNew {
    /// The test builds after 1.30.0, newest first; merged into one entry at the next public release (spec WN-4).
    static let testBuilds130: [WhatsNewRelease] = [
        WhatsNewRelease(version: "1.30.1", sections: [
            WhatsNewSection(title: "Tabs", symbol: "rectangle.split.2x1", items: [
                WhatsNewItem(symbol: "arrow.left.arrow.right", title: "Tabs slide both ways",
                             text: "Going back from Weather to Calendar, or Batteries to System, slides like going forward.")
            ])
        ])
    ]
}
