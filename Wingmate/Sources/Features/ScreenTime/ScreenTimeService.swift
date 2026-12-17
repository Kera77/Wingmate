import AppKit
import Observation

/// Screen Time as macOS recorded it on this Mac (spec SY-21…SY-27): read while something shows it, never kept.
@MainActor
@Observable
final class ScreenTimeService {
    static let shared = ScreenTimeService()

    /// nil: not read yet.
    private(set) var result: Result<ScreenTimeRecords, ScreenTimeError>?
    @ObservationIgnored private var isReading = false
    @ObservationIgnored private var readAt = Date.distantPast

    /// Open, the tab reads this often (spec SY-22).
    static let interval: TimeInterval = 300

    func summary(_ period: ScreenTimePeriod, now: Date = Date()) -> ScreenTimeSummary? {
        guard case .success(let records) = result else { return nil }
        return ScreenTimeSummary(records, period: period, now: now)
    }

    /// One line for the Wings and the preview.
    var todayText: String {
        summary(.today).map { "Today " + ScreenTimeSummary.time($0.total) } ?? "Open for details"
    }

    /// Reads again when the last reading is older than five minutes, or failed.
    func refreshIfStale() async {
        guard !isReading, !AppInfo.isUITesting else { return }
        if case .success = result, Date().timeIntervalSince(readAt) < Self.interval - 1 { return }
        isReading = true
        defer { isReading = false }
        let start = ScreenTimePeriod.week.interval(now: Date()).start
        let reading = await Task.detached { Self.read(since: start) }.value
        if reading != result { Self.log(reading) }
        result = reading
        readAt = Date()
    }

    private nonisolated static func read(since start: Date) -> Result<ScreenTimeRecords, ScreenTimeError> {
        guard let path = ScreenTimeDatabase.defaultPath else { return .failure(.noData) }
        do {
            let records = try ScreenTimeDatabase(path: path).records(since: start)
            return records.blocks.isEmpty ? .failure(.noData) : .success(records)
        } catch let error as ScreenTimeError {
            return .failure(error)
        } catch {
            return .failure(.noData)
        }
    }

    /// Counts and errors only, never an app's or a website's name (spec SY-27).
    private static func log(_ reading: Result<ScreenTimeRecords, ScreenTimeError>) {
        switch reading {
        case .success(let records):
            DiagnosticsLog.append("stats", "screen time: \(records.blocks.count) blocks, \(records.timed.count) timed, "
                + "\(records.categories.count) categories, \(records.counted?.count ?? -1) counted")
        case .failure(let error): DiagnosticsLog.append("stats", "screen time: \(error)")
        }
    }

    static func openSystemSettings() {
        guard let url = URL(string: "x-apple.systempreferences:com.apple.Screen-Time-Settings.extension") else { return }
        NSWorkspace.shared.open(url)
    }
}
