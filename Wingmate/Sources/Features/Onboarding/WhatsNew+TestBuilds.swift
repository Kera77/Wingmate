import Foundation

extension WhatsNew {
    /// The test builds after 1.28.0, newest first; merged into one entry at the next public release (spec WN-4).
    static let testBuilds129: [WhatsNewRelease] = [
        WhatsNewRelease(version: "1.28.7", items: [
            WhatsNewItem(symbol: "circle.dashed", title: "Usage ring and deploy dots",
                         text: "The usage number has its ring back; a deploy shows a dot per step beside its count.")
        ]),
        WhatsNewRelease(version: "1.28.6", items: [
            WhatsNewItem(symbol: "list.bullet.rectangle", title: "Session details at once",
                         text: "Hovering the session icon shows the current session opened, with every deploy step."),
            WhatsNewItem(symbol: "arrow.right", title: "From usage to session",
                         text: "In Wings the limits drop down under the number, so you can move straight on to the session icon."),
            WhatsNewItem(symbol: "arrow.up.left.and.arrow.down.right", title: "Pinch opens with content",
                         text: "Pinching open Tasks or Reminders no longer shows an empty panel.")
        ]),
        WhatsNewRelease(version: "1.28.5", items: [
            WhatsNewItem(symbol: "capsule", title: "One AI pill",
                         text: "Usage number and session icon share a pill; its outline shows the usage, or the deploy's steps."),
            WhatsNewItem(symbol: "arrow.up.left.and.arrow.down.right", title: "Quicker pinch open",
                         text: "Pinching open a drop-down's module, such as Tasks, opens on a module that is already built.")
        ]),
        WhatsNewRelease(version: "1.28.4", items: [
            WhatsNewItem(symbol: "circle.circle", title: "AI rings as one",
                         text: "The session ring is as thick as the usage ring, and both sit on a visible shared background.")
        ]),
        WhatsNewRelease(version: "1.28.3", items: [
            WhatsNewItem(symbol: "hand.point.up", title: "Swipe a countdown away",
                         text: "Hover a meeting countdown and swipe up to hide it, no need to aim for the X.")
        ]),
        WhatsNewRelease(version: "1.28.2", items: [
            WhatsNewItem(symbol: "circle.circle", title: "Session ring beside the usage",
                         text: "The session's state and its deploy show on a ring as large as the usage, on a shared background."),
            WhatsNewItem(symbol: "checkmark.circle", title: "Green tick, then gone",
                         text: "The usage ring always shows what you used; both rings go two minutes after the work is done.")
        ]),
        WhatsNewRelease(version: "1.28.1", items: [
            WhatsNewItem(symbol: "bell.badge", title: "Notifications wait on the notch",
                         text: "With notices beside the notch, a new one waits while the pointer is on the notch."),
            WhatsNewItem(symbol: "video.fill", title: "Compact Join",
                         text: "Where \"Join\" does not fit, the button shows only the camera.")
        ])
    ]
}
