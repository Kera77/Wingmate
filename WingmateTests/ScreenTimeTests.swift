import Foundation
import SQLite3
import Testing
@testable import Wingmate

/// Screen Time's store read and added up (spec SY-22…SY-24).
struct ScreenTimeTests {
    private let calendar = Calendar.current
    private var now: Date { calendar.date(from: DateComponents(year: 2026, month: 12, day: 17, hour: 15)) ?? Date() }

    private func hour(_ hour: Int, daysAgo: Int = 0) -> Date {
        let day = calendar.date(byAdding: .day, value: -daysAgo, to: calendar.startOfDay(for: now)) ?? now
        return calendar.date(byAdding: .hour, value: hour, to: day) ?? day
    }

    @Test func aPeriodIsAddedUp() {
        let records = ScreenTimeRecords(
            blocks: [
                .init(start: hour(9), seconds: 600, loosePickups: 1, firstPickup: hour(9).addingTimeInterval(60), longestSession: 300),
                .init(start: hour(10), seconds: 1200, longestSession: 900),
                .init(start: hour(9, daysAgo: 1), seconds: 3600)
            ],
            timed: [
                .init(start: hour(9), app: "a", seconds: 200), .init(start: hour(10), app: "a", seconds: 300),
                .init(start: hour(10), app: "b", seconds: 900), .init(start: hour(10), website: "example.com", seconds: 50)
            ],
            categories: [.init(start: hour(9), identifier: "DH1005", seconds: 600)],
            counted: [.init(start: hour(9), app: "a", notifications: 4, pickups: 2)]
        )
        let today = ScreenTimeSummary(records, period: .today, now: now)
        #expect(today.total == 1800 && today.bars.count == 24 && today.bars[10].seconds == 1200)
        #expect(today.apps == [.init(id: "b", amount: 900), .init(id: "a", amount: 500)])
        #expect(today.websites.map(\.id) == ["example.com"])
        #expect(today.categories.map(\.id) == ["Productivity & Finance"])
        #expect(today.pickups == 3 && today.notificationCount == 4 && today.longestSession == 900)
        #expect(today.firstPickup == hour(9).addingTimeInterval(60))
        #expect(ScreenTimeSummary(records, period: .yesterday, now: now).total == 3600)
        let week = ScreenTimeSummary(records, period: .week, now: now)
        #expect(week.total == 5400 && week.bars.count == 7 && week.usedDays == 2)
    }

    /// What this macOS does not count is not shown as 0 (spec SY-24).
    @Test func missingCountsStayMissing() {
        let summary = ScreenTimeSummary(ScreenTimeRecords(), period: .today, now: now)
        #expect(summary.pickups == nil && summary.notificationCount == nil && summary.longestSession == nil)
        #expect(ScreenTimeSummary.time(30) == "<1m" && ScreenTimeSummary.time(7500) == "2h 5m")
    }

    /// The tables as Core Data makes them of Apple's model; another device's usage is left out.
    @Test func theStoreIsRead() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("screentime-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let path = folder.appendingPathComponent("RMAdminStore-Local.sqlite").path
        #expect(throws: ScreenTimeError.noData) { try ScreenTimeDatabase(path: path) }
        // A folder closed to the app is not an empty Screen Time (spec SY-28).
        #expect(chmod(folder.path, 0) == 0)
        #expect(throws: ScreenTimeError.noAccess) { try ScreenTimeDatabase(path: path) }
        #expect(chmod(folder.path, 0o700) == 0)
        let start = Int(hour(9).timeIntervalSinceReferenceDate)
        var handle: OpaquePointer?
        sqlite3_open(path, &handle)
        let code = sqlite3_exec(handle, """
            CREATE TABLE ZCOREDEVICE (Z_PK INTEGER, ZLOCALUSERDEVICESTATE INTEGER);
            CREATE TABLE ZUSAGE (Z_PK INTEGER, ZDEVICE INTEGER);
            CREATE TABLE ZUSAGEBLOCK (Z_PK INTEGER, ZUSAGE INTEGER, ZSTARTDATE TIMESTAMP, ZSCREENTIMEINSECONDS INTEGER,
                ZFIRSTPICKUPDATE TIMESTAMP, ZLONGESTSESSIONSTARTDATE TIMESTAMP, ZLONGESTSESSIONENDDATE TIMESTAMP);
            CREATE TABLE ZUSAGECATEGORY (Z_PK INTEGER, ZBLOCK INTEGER, ZIDENTIFIER VARCHAR, ZTOTALTIMEINSECONDS INTEGER);
            CREATE TABLE ZUSAGETIMEDITEM (ZCATEGORY INTEGER, ZBUNDLEIDENTIFIER VARCHAR, ZDOMAIN VARCHAR, ZTOTALTIMEINSECONDS INTEGER);
            INSERT INTO ZCOREDEVICE VALUES (1, 1), (2, NULL);
            INSERT INTO ZUSAGE VALUES (1, 1), (2, 2);
            INSERT INTO ZUSAGEBLOCK VALUES (1, 1, \(start), 600, NULL, \(start), \(start + 120)), (2, 2, \(start), 999, NULL, NULL, NULL);
            INSERT INTO ZUSAGECATEGORY VALUES (1, 1, 'DH1005', 600);
            INSERT INTO ZUSAGETIMEDITEM VALUES (1, 'com.apple.dt.Xcode', NULL, 600);
            """, nil, nil, nil)
        sqlite3_close(handle)
        #expect(code == SQLITE_OK)
        let records = try ScreenTimeDatabase(path: path).records(since: hour(0))
        #expect(records.blocks.map(\.seconds) == [600] && records.blocks.first?.longestSession == 120)
        #expect(records.timed == [.init(start: hour(9), app: "com.apple.dt.Xcode", seconds: 600)])
        #expect(records.categories.map(\.identifier) == ["DH1005"])
        #expect(records.counted == nil)
    }
    /// Screen Time's store closed: app and website use comes from macOS's other record (spec SY-28).
    @Test func theOtherRecordIsReadWhenTheStoreIsClosed() throws {
        let path = FileManager.default.temporaryDirectory.appendingPathComponent("knowledge-\(UUID().uuidString).db").path
        defer { try? FileManager.default.removeItem(atPath: path) }
        func time(_ from: Int, _ minute: Int) -> Int { Int(hour(from).timeIntervalSinceReferenceDate) + minute * 60 }
        var handle: OpaquePointer?
        sqlite3_open(path, &handle)
        let code = sqlite3_exec(handle, """
            CREATE TABLE ZSOURCE (Z_PK INTEGER, ZDEVICEID VARCHAR);
            CREATE TABLE ZSTRUCTUREDMETADATA (Z_PK INTEGER, Z_DKDIGITALHEALTHMETADATAKEY__WEBDOMAIN VARCHAR);
            CREATE TABLE ZOBJECT (ZSTREAMNAME VARCHAR, ZVALUESTRING VARCHAR, ZSTARTDATE TIMESTAMP, ZENDDATE TIMESTAMP,
                ZSOURCE INTEGER, ZSTRUCTUREDMETADATA INTEGER);
            INSERT INTO ZSOURCE VALUES (1, 'phone');
            INSERT INTO ZSTRUCTUREDMETADATA VALUES (1, 'example.com');
            INSERT INTO ZOBJECT VALUES ('/app/usage', 'a', \(time(9, 50)), \(time(10, 10)), NULL, NULL),
                ('/app/usage', 'b', \(time(10, 5)), \(time(10, 20)), NULL, NULL),
                ('/app/usage', 'phone', \(time(9, 0)), \(time(10, 0)), 1, NULL),
                ('/app/webUsage', 'browser', \(time(10, 0)), \(time(10, 3)), NULL, 1),
                ('/display/isBacklit', NULL, \(time(8, 0)), \(time(12, 0)), NULL, NULL);
            """, nil, nil, nil)
        sqlite3_close(handle)
        #expect(code == SQLITE_OK)
        let records = try ScreenTimeDatabase.read(since: hour(0), now: now, store: path + ".missing", knowledge: path)
        let today = ScreenTimeSummary(records, period: .today, now: now)
        // Two apps at once count once; the hour's end cuts a use in two.
        #expect(today.total == 1800 && today.bars[9].seconds == 600 && today.bars[10].seconds == 1200)
        #expect(today.apps == [.init(id: "a", amount: 1200), .init(id: "b", amount: 900)])
        #expect(today.websites == [.init(id: "example.com", amount: 180)])
        #expect(today.longestSession == 1800 && today.categories.isEmpty && today.notificationCount == nil)
    }
}
