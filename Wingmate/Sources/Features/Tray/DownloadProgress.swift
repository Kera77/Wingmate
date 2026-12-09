import Foundation

/// Downloads still running in ~/Downloads, from the progress the browsers publish (spec FT-21…FT-23).
/// It only listens; it does not read the folder over and over.
@MainActor
final class DownloadProgress {
    struct Summary: Equatable {
        /// 0…1, or nil when no download says its size.
        let fraction: Double?
        let count: Int
        let bytes: Int64

        var line: String {
            let amount = fraction.map { "\(Int(($0 * 100).rounded(.down)))%" }
                ?? ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file)
            return count > 1 ? "\(count)× · \(amount)" : amount
        }
    }

    /// Shown only once a download has run this long, so quick ones do not flicker (spec FT-21).
    nonisolated static let delay: TimeInterval = 3

    private let changed: (Summary?) -> Void
    private let box = ProgressBox()
    private var subscriber: Any?
    private var timer: Timer?

    init(changed: @escaping (Summary?) -> Void) {
        self.changed = changed
    }

    func start(folder: URL? = FileManager.default.urls(for: .downloadsDirectory, in: .userDomainMask).first) {
        guard subscriber == nil, let folder else { return }
        let box = box
        subscriber = Progress.addSubscriber(forFileURL: folder) { progress in
            let id = box.add(progress)
            Task { @MainActor [weak self] in self?.ensureTimer() }
            return { box.remove(id) }
        }
    }

    /// Ticks only while a download runs.
    private func ensureTimer() {
        guard timer == nil else { return }
        timer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.tick() }
        }
    }

    func stop() {
        if let subscriber { Progress.removeSubscriber(subscriber) }
        subscriber = nil
        timer?.invalidate()
        timer = nil
        changed(nil)
    }

    private var lastSummary: Summary?

    private func tick() {
        let entries = box.snapshot()
        if entries.isEmpty {
            timer?.invalidate()
            timer = nil
        }
        let summary = Self.summary(of: entries, now: Date())
        guard summary != lastSummary else { return }
        lastSummary = summary
        changed(summary)
    }

    /// The downloads together; nil when none has run long enough.
    nonisolated static func summary(of entries: [ProgressBox.Entry], now: Date) -> Summary? {
        let shown = entries.filter { now.timeIntervalSince($0.started) >= delay && !$0.finished }
        guard !shown.isEmpty else { return nil }
        let known = shown.filter { $0.total > 0 }
        let fraction: Double? = known.count == shown.count
            ? Double(known.map(\.completed).reduce(0, +)) / Double(max(known.map(\.total).reduce(0, +), 1)) : nil
        return Summary(fraction: fraction.map { min(max($0, 0), 1) }, count: shown.count,
                       bytes: shown.map(\.completed).reduce(0, +))
    }
}

/// The published progresses, read from the main actor and written from the subscriber's thread.
final class ProgressBox: @unchecked Sendable {
    struct Entry: Sendable {
        let started: Date
        let completed: Int64
        let total: Int64
        let finished: Bool
    }

    private let lock = NSLock()
    private var items: [UUID: (progress: Progress, started: Date)] = [:]

    func add(_ progress: Progress) -> UUID {
        let id = UUID()
        lock.withLock { items[id] = (progress, Date()) }
        return id
    }

    func remove(_ id: UUID) {
        _ = lock.withLock { items.removeValue(forKey: id) }
    }

    func snapshot() -> [Entry] {
        lock.withLock {
            items.values.map { item in
                Entry(started: item.started, completed: item.progress.completedUnitCount, total: item.progress.totalUnitCount,
                      finished: item.progress.isFinished || item.progress.isCancelled)
            }
        }
    }
}

import SwiftUI

/// The download icon in a ring filling clockwise from the top; a turning ring when the size is unknown (spec FT-21).
struct DownloadRing: View {
    let progress: Double

    var body: some View {
        ZStack {
            Circle().stroke(Color.white.level(0.2), lineWidth: 2)
            if progress >= 0 {
                Circle().trim(from: 0, to: progress)
                    .stroke(Theme.blue, style: StrokeStyle(lineWidth: 2, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .animation(.smooth(duration: 0.4), value: progress)
            } else {
                TimelineView(.animation(minimumInterval: 1.0 / 20)) { context in
                    Circle().trim(from: 0, to: 0.25)
                        .stroke(Theme.blue, style: StrokeStyle(lineWidth: 2, lineCap: .round))
                        .rotationEffect(.degrees(context.date.timeIntervalSinceReferenceDate * 240))
                }
            }
            Image(systemName: "arrow.down").font(.notch(size: 8, weight: .bold)).foregroundStyle(Theme.blue)
        }
        .frame(width: 16, height: 16)
        .accessibilityLabel("Downloading")
    }
}
