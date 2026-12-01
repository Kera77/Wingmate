import Foundation

extension WhatsNew {
    /// The test builds after 1.16.0, newest first; merged into one entry at the next public release (spec WN-4).
    static let testBuilds112: [WhatsNewRelease] = [
        WhatsNewRelease(version: "1.16.1", items: [
            WhatsNewItem(symbol: "app.badge", title: "Badges nearest the notch stay",
                         text: "When badges do not fit, the left icons step aside first, then the far-left badges go behind the +."),
            WhatsNewItem(symbol: "bell", title: "Spencer after login",
                         text: "A minute after you log in, the layout for your displays is set; the MacBook alone is recognised too.")
        ])
    ]
}
