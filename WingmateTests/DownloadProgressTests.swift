import Foundation
import Testing
@testable import Wingmate

/// Running downloads beside the notch (spec FT-21, FT-22).
struct DownloadProgressTests {
    @Test func quickDownloadsDoNotShowAndSeveralAddUp() {
        let now = Date()
        let young = ProgressBox.Entry(started: now.addingTimeInterval(-1), completed: 5, total: 10, finished: false)
        #expect(DownloadProgress.summary(of: [young], now: now) == nil)
        let first = ProgressBox.Entry(started: now.addingTimeInterval(-5), completed: 50, total: 100, finished: false)
        let second = ProgressBox.Entry(started: now.addingTimeInterval(-4), completed: 0, total: 100, finished: false)
        let summary = DownloadProgress.summary(of: [first, second, young], now: now)
        #expect(summary?.count == 2)
        #expect(summary?.fraction == 0.25)
        #expect(summary?.line == "2× · 25%")
    }

    @Test func unknownSizeShowsBytes() {
        let now = Date()
        let entry = ProgressBox.Entry(started: now.addingTimeInterval(-5), completed: 2_000_000, total: -1, finished: false)
        let summary = DownloadProgress.summary(of: [entry], now: now)
        #expect(summary?.fraction == nil)
        #expect(summary?.line.contains("MB") == true)
    }
}
