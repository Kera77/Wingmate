import Foundation

/// The other place macOS records app and website use in (`knowledgeC.db`): read where Screen Time's own store
/// is closed to every app. It knows no categories, pickups or notifications (spec SY-28).
extension ScreenTimeDatabase {
    static var knowledgePath: String { NSHomeDirectory() + "/Library/Application Support/Knowledge/knowledgeC.db" }
    private struct Use {
        let time: DateInterval
        var app: String?
        var website: String?
    }

    /// Uses this close to each other are one session.
    private static let sessionGap: TimeInterval = 60

    /// Screen Time's own store, else the one above. Without either, why the second one could not be read.
    static func read(since start: Date, now: Date = Date(), store: String? = defaultPath, knowledge: String = knowledgePath)
        throws -> ScreenTimeRecords {
        if let store, let records = try? ScreenTimeDatabase(path: store).records(since: start), !records.blocks.isEmpty { return records }
        return try ScreenTimeDatabase(path: knowledge).knowledgeRecords(since: start, now: now)
    }

    func knowledgeRecords(since start: Date, now: Date) throws -> ScreenTimeRecords {
        let span = DateInterval(start: start, end: max(now, start))
        // Uses synced from another device name it.
        let uses = try query("""
            SELECT o.ZSTARTDATE, o.ZENDDATE, o.ZSTREAMNAME = '/app/usage', o.ZVALUESTRING, m.Z_DKDIGITALHEALTHMETADATAKEY__WEBDOMAIN
            FROM ZOBJECT o LEFT JOIN ZSOURCE s ON s.Z_PK = o.ZSOURCE LEFT JOIN ZSTRUCTUREDMETADATA m ON m.Z_PK = o.ZSTRUCTUREDMETADATA
            WHERE o.ZSTREAMNAME IN ('/app/usage', '/app/webUsage') AND s.ZDEVICEID IS NULL
            AND o.ZENDDATE > \(Int(start.timeIntervalSinceReferenceDate)) ORDER BY o.ZSTARTDATE
            """) { row -> Use? in
            guard let from = Self.date(row, 0), let until = Self.date(row, 1), until > from,
                  let time = DateInterval(start: from, end: until).intersection(with: span)
            else { return nil }
            return Self.flag(row, 2) ? Use(time: time, app: Self.text(row, 3)) : Use(time: time, website: Self.text(row, 4))
        }.compactMap { $0 }
        var records = ScreenTimeRecords()
        records.timed = uses.flatMap { use in
            Self.hours(of: use.time).map { .init(start: $0.start, app: use.app, website: use.website, seconds: $0.duration) }
        }
        // Two apps used at once count once in the total.
        records.blocks = Self.merged(uses.filter { $0.app != nil }.map(\.time), gap: 0).flatMap(Self.hours).map {
            .init(start: $0.start, seconds: $0.duration)
        } + Self.merged(uses.filter { $0.app != nil }.map(\.time), gap: Self.sessionGap).map {
            .init(start: $0.start, seconds: 0, longestSession: $0.duration)
        }
        return records
    }

    /// Sorted intervals joined where they meet or stand at most `gap` apart.
    static func merged(_ intervals: [DateInterval], gap: TimeInterval) -> [DateInterval] {
        intervals.reduce(into: []) { joined, next in
            if let last = joined.last, next.start.timeIntervalSince(last.end) <= gap {
                joined[joined.count - 1].end = max(last.end, next.end)
            } else {
                joined.append(next)
            }
        }
    }

    /// Cut at every full hour, so each piece belongs to one bar.
    static func hours(of interval: DateInterval) -> [DateInterval] {
        var pieces: [DateInterval] = [], start = interval.start
        while start < interval.end {
            let hour = Calendar.current.dateInterval(of: .hour, for: start)?.end ?? interval.end
            let end = min(max(hour, start.addingTimeInterval(1)), interval.end)
            pieces.append(DateInterval(start: start, end: end))
            start = end
        }
        return pieces
    }
}
