import Foundation
import SQLite3

/// What Screen Time recorded, hour by hour, as macOS keeps it (spec SY-24).
struct ScreenTimeRecords: Equatable, Sendable {
    struct Block: Equatable, Sendable {
        let start: Date
        let seconds: Double
        var loosePickups = 0
        var firstPickup: Date?
        var longestSession: TimeInterval = 0
    }

    struct Timed: Equatable, Sendable {
        let start: Date
        var app: String?
        var website: String?
        let seconds: Double
    }

    struct Category: Equatable, Sendable {
        let start: Date
        let identifier: String
        let seconds: Double
    }

    struct Counted: Equatable, Sendable {
        let start: Date
        let app: String
        let notifications: Int
        let pickups: Int
    }

    var blocks: [Block] = []
    var timed: [Timed] = []
    var categories: [Category] = []
    /// nil: this macOS keeps no counts (spec SY-24).
    var counted: [Counted]?
}

enum ScreenTimeError: Error, Equatable {
    /// No Full Disk Access.
    case noAccess
    /// Screen Time is off, or nothing is recorded yet.
    case noData
    /// macOS changed the database; only table and column names, never what it holds (spec SY-27).
    case layout(String)
}

/// Read-only access to Screen Time's own store on this Mac (spec SY-22). The tables are Core Data's, as
/// the `ScreenTime` model in ScreenTimeCore.framework describes them.
final class ScreenTimeDatabase {
    private var handle: OpaquePointer?

    static var defaultPath: String? {
        var buffer = [CChar](repeating: 0, count: Int(PATH_MAX))
        guard confstr(_CS_DARWIN_USER_DIR, &buffer, buffer.count) > 0 else { return nil }
        let folder = buffer.withUnsafeBufferPointer { pointer in pointer.baseAddress.map { String(cString: $0) } }
        return folder.map { $0 + "com.apple.ScreenTimeAgent/Store/RMAdminStore-Local.sqlite" }
    }

    init(path: String) throws {
        do {
            let names = try FileManager.default.contentsOfDirectory(atPath: (path as NSString).deletingLastPathComponent)
            guard names.contains((path as NSString).lastPathComponent) else { throw ScreenTimeError.noData }
        } catch let error as CocoaError {
            throw error.code == .fileReadNoPermission ? ScreenTimeError.noAccess : .noData
        }
        guard sqlite3_open_v2(path, &handle, SQLITE_OPEN_READONLY | SQLITE_OPEN_NOMUTEX, nil) == SQLITE_OK else {
            sqlite3_close(handle)
            handle = nil
            throw ScreenTimeError.noAccess
        }
        sqlite3_busy_timeout(handle, 500)
    }

    deinit { sqlite3_close(handle) }

    func records(since start: Date) throws -> ScreenTimeRecords {
        let mine = try localOnly()
        let since = "b.ZSTARTDATE >= \(Int(start.timeIntervalSinceReferenceDate))\(mine)"
        var records = ScreenTimeRecords()
        let columns = try columns(of: "ZUSAGEBLOCK")
        func optional(_ name: String) -> String { columns.contains(name) ? "b." + name : "NULL" }
        records.blocks = try query("""
            SELECT b.ZSTARTDATE, b.ZSCREENTIMEINSECONDS, \(optional("ZNUMBEROFPICKUPSWITHOUTAPPLICATIONUSAGE")),
            \(optional("ZFIRSTPICKUPDATE")), \(optional("ZLONGESTSESSIONSTARTDATE")), \(optional("ZLONGESTSESSIONENDDATE"))
            FROM ZUSAGEBLOCK b WHERE \(since)
            """) { row in
            let session = zip2(Self.date(row, 4), Self.date(row, 5)).map { $1.timeIntervalSince($0) }
            return ScreenTimeRecords.Block(
                start: Self.date(row, 0) ?? start, seconds: sqlite3_column_double(row, 1),
                loosePickups: Int(sqlite3_column_int64(row, 2)), firstPickup: Self.date(row, 3),
                longestSession: max(session ?? 0, 0)
            )
        }
        records.timed = try query("""
            SELECT b.ZSTARTDATE, i.ZBUNDLEIDENTIFIER, i.ZDOMAIN, i.ZTOTALTIMEINSECONDS FROM ZUSAGETIMEDITEM i
            JOIN ZUSAGECATEGORY c ON c.Z_PK = i.ZCATEGORY JOIN ZUSAGEBLOCK b ON b.Z_PK = c.ZBLOCK WHERE \(since)
            """) { row in
            ScreenTimeRecords.Timed(
                start: Self.date(row, 0) ?? start, app: Self.text(row, 1), website: Self.text(row, 2),
                seconds: sqlite3_column_double(row, 3)
            )
        }
        records.categories = try query("""
            SELECT b.ZSTARTDATE, c.ZIDENTIFIER, c.ZTOTALTIMEINSECONDS FROM ZUSAGECATEGORY c
            JOIN ZUSAGEBLOCK b ON b.Z_PK = c.ZBLOCK WHERE \(since)
            """) { row in
            ScreenTimeRecords.Category(
                start: Self.date(row, 0) ?? start, identifier: Self.text(row, 1) ?? "", seconds: sqlite3_column_double(row, 2)
            )
        }
        guard try !self.columns(of: "ZUSAGECOUNTEDITEM").isEmpty else { return records }
        records.counted = try query("""
            SELECT b.ZSTARTDATE, i.ZBUNDLEIDENTIFIER, i.ZNUMBEROFNOTIFICATIONS, i.ZNUMBEROFPICKUPS FROM ZUSAGECOUNTEDITEM i
            JOIN ZUSAGEBLOCK b ON b.Z_PK = i.ZBLOCK WHERE \(since)
            """) { row in
            ScreenTimeRecords.Counted(
                start: Self.date(row, 0) ?? start, app: Self.text(row, 1) ?? "",
                notifications: Int(sqlite3_column_int64(row, 2)), pickups: Int(sqlite3_column_int64(row, 3))
            )
        }
        return records
    }

    /// Only this Mac's usage, should the store know other devices too (spec SY-24).
    private func localOnly() throws -> String {
        guard try columns(of: "ZCOREDEVICE").contains("ZLOCALUSERDEVICESTATE"), try columns(of: "ZUSAGE").contains("ZDEVICE")
        else { return "" }
        let usages = try query("""
            SELECT u.Z_PK FROM ZUSAGE u JOIN ZCOREDEVICE d ON d.Z_PK = u.ZDEVICE WHERE d.ZLOCALUSERDEVICESTATE IS NOT NULL
            """) { sqlite3_column_int64($0, 0) }
        return usages.isEmpty ? "" : " AND b.ZUSAGE IN (\(usages.map(String.init).joined(separator: ",")))"
    }

    private func columns(of table: String) throws -> Set<String> {
        Set(try query("PRAGMA table_info(\(table))") { Self.text($0, 1) ?? "" })
    }

    private func query<Row>(_ sql: String, row: (OpaquePointer) -> Row) throws -> [Row] {
        var statement: OpaquePointer?
        guard sqlite3_prepare_v2(handle, sql, -1, &statement, nil) == SQLITE_OK, let statement else { throw failure }
        defer { sqlite3_finalize(statement) }
        var rows: [Row] = []
        while true {
            switch sqlite3_step(statement) {
            case SQLITE_ROW: rows.append(row(statement))
            case SQLITE_DONE: return rows
            default: throw failure
            }
        }
    }

    private var failure: ScreenTimeError {
        let code = sqlite3_errcode(handle)
        if code == SQLITE_CANTOPEN || code == SQLITE_AUTH || code == SQLITE_PERM { return .noAccess }
        return .layout(handle.map { String(cString: sqlite3_errmsg($0)) } ?? "no connection")
    }

    private static func text(_ row: OpaquePointer, _ column: Int32) -> String? {
        sqlite3_column_text(row, column).map { String(cString: $0) }
    }

    /// Core Data's dates count from 2001.
    private static func date(_ row: OpaquePointer, _ column: Int32) -> Date? {
        sqlite3_column_type(row, column) == SQLITE_NULL ? nil : Date(timeIntervalSinceReferenceDate: sqlite3_column_double(row, column))
    }
}

private func zip2<A, B>(_ first: A?, _ second: B?) -> (A, B)? {
    guard let first, let second else { return nil }
    return (first, second)
}
