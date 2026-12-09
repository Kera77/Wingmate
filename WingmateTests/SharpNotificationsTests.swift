import Foundation
import Testing

/// The notifications module's rows stay on whole points, so its text stays sharp on 1× displays
/// (spec E-42, E-49): it broke twice when a row lost this; the source is checked.
struct SharpNotificationsTests {
    private static func source(_ path: String) throws -> String {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        return try String(contentsOf: root.appendingPathComponent("Wingmate/Sources/Features/" + path), encoding: .utf8)
    }

    @Test(arguments: [
        ("Notifications/NotificationViews.swift", 2),
        ("Beeper/NotificationTabs.swift", 1),
        ("Beeper/BeeperUnreadCard.swift", 1),
        ("Teams/ChatColumnsView.swift", 2)
    ])
    func rowsStayOnWholePoints(file: String, count: Int) throws {
        #expect(try Self.source(file).components(separatedBy: ".wholePoints()").count - 1 >= count)
    }
}
