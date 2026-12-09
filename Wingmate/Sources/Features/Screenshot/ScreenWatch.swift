import AppKit
import Observation

/// A part of the screen Wingmate reads until a rule is met (spec WA-1…WA-5).
struct ScreenWatch: Identifiable, Equatable {
    enum Rule: Equatable {
        case changes
        case stopsChanging
        case shows(String)
        case reaches(Double, atLeast: Bool)

        var title: String {
            switch self {
            case .changes: "When it changes"
            case .stopsChanging: "When it stops changing"
            case .shows(let text): "When it shows “\(text)”"
            case .reaches(let value, let atLeast): "When the number is \(atLeast ? "≥" : "≤") \(ScreenWatch.format(value))"
            }
        }
    }

    /// The area: a part of one window (followed when it moves), or a fixed part of a display.
    enum Area: Equatable {
        /// Points from the window's top left corner.
        case window(CGWindowID, CGRect)
        /// AppKit global coordinates.
        case display(CGRect)
    }

    let id = UUID()
    let area: Area
    let rule: Rule
    let since = Date()
    var reading = ""
    var fingerprint: Data?
    var changedAt: Date?
    var thumbnail: NSImage?

    /// "73%": the first number, else the start of the text (spec WA-4).
    var shortReading: String {
        if let number = ScreenWatch.firstNumber(in: reading) { return ScreenWatch.format(number) }
        return String(reading.split(whereSeparator: \.isNewline).first?.prefix(12) ?? "")
    }

    static func format(_ value: Double) -> String {
        value == value.rounded() ? String(Int(value)) : String(format: "%.1f", value)
    }

    /// The first number in the text: "73%" is 73, "1 234,5" is 1234.5.
    nonisolated static func firstNumber(in text: String) -> Double? {
        guard let range = text.range(of: #"-?\d[\d \u{00A0}]*(?:[.,]\d+)?"#, options: .regularExpression) else { return nil }
        let cleaned = text[range].replacingOccurrences(of: " ", with: "").replacingOccurrences(of: "\u{00A0}", with: "")
            .replacingOccurrences(of: ",", with: ".")
        return Double(cleaned)
    }

    /// Whether the rule is met by the new reading (spec WA-2). `previous` is the reading before it.
    nonisolated static func isMet(
        _ rule: Rule, reading: String, changed: Bool, changedAt: Date?, now: Date, stillFor: TimeInterval = 30
    ) -> Bool {
        switch rule {
        case .changes: return changed
        case .stopsChanging:
            guard let changedAt, !changed else { return false }
            return now.timeIntervalSince(changedAt) >= stillFor
        case .shows(let text): return reading.localizedCaseInsensitiveContains(text)
        case .reaches(let value, let atLeast):
            guard let number = firstNumber(in: reading) else { return false }
            return atLeast ? number >= value : number <= value
        }
    }
}

/// The watches, read every two seconds (five on battery), on the Mac only (spec WA-3).
@MainActor
@Observable
final class ScreenWatchService {
    static let shared = ScreenWatchService()
    static let limit = 3

    private(set) var watches: [ScreenWatch] = []
    /// Tells when a rule is met or the window closed.
    @ObservationIgnored var announce: (StickyNotice) -> Void = { _ in }
    @ObservationIgnored private var loop: Task<Void, Never>?

    var isFull: Bool { watches.count >= Self.limit }

    func start(_ area: ScreenWatch.Area, rule: ScreenWatch.Rule) {
        guard !isFull else { return }
        watches.append(ScreenWatch(area: area, rule: rule))
        DiagnosticsLog.append("watch", "started (\(watches.count) running)")
        runIfNeeded()
    }

    func stop(_ id: ScreenWatch.ID) {
        watches.removeAll { $0.id == id }
        DiagnosticsLog.append("watch", "stopped")
    }

    private func runIfNeeded() {
        guard loop == nil else { return }
        loop = Task { [weak self] in
            while let self, !self.watches.isEmpty, !Task.isCancelled {
                await self.readAll()
                let seconds: Double = PowerMonitor.shared.conditions.onBattery ? 5 : 2
                try? await Task.sleep(for: .seconds(seconds))
            }
            self?.loop = nil
        }
    }

    private func readAll() async {
        for watch in watches {
            guard !PowerMonitor.shared.conditions.isPaused else { return }
            await read(watch.id)
        }
    }

    private func read(_ id: ScreenWatch.ID) async {
        guard let watch = watches.first(where: { $0.id == id }) else { return }
        guard let image = await Self.capture(watch.area) else {
            if case let .window(windowID, _) = watch.area, Self.frame(of: windowID) == nil {
                stop(id)
                announce(StickyNotice(title: "The window closed", detail: "Watching stopped", date: Date(), symbol: "eye.slash",
                                      sourceName: "Watch", stays: 5, alert: .watch))
            }
            return
        }
        let text = await ScreenTools.text(in: image)
        let fingerprint = text.isEmpty ? Self.fingerprint(of: image) : nil
        guard let index = watches.firstIndex(where: { $0.id == id }) else { return }
        let first = watches[index].reading.isEmpty && watches[index].fingerprint == nil
        let changed = !first && (text != watches[index].reading || fingerprint != watches[index].fingerprint)
        let now = Date()
        watches[index].reading = text
        watches[index].fingerprint = fingerprint
        watches[index].thumbnail = NSImage(cgImage: image, size: .zero)
        if changed { watches[index].changedAt = now }
        if ScreenWatch.isMet(watches[index].rule, reading: text, changed: changed, changedAt: watches[index].changedAt, now: now) {
            met(watches[index])
        }
    }

    private func met(_ watch: ScreenWatch) {
        stop(watch.id)
        DiagnosticsLog.append("watch", "rule met")
        var notice = StickyNotice(title: watch.rule.title.replacingOccurrences(of: "When ", with: "Watched area: "),
                                  detail: String(watch.reading.prefix(80)), date: Date(), symbol: "eye",
                                  sourceName: "Watch", alert: .watch)
        if case let .window(windowID, _) = watch.area { notice.appIdentifier = Self.owner(of: windowID) }
        announce(notice)
    }

    // MARK: - Reading the screen

    private static func capture(_ area: ScreenWatch.Area) async -> CGImage? {
        switch area {
        case let .display(rect):
            guard let screen = NSScreen.screens.first(where: { $0.frame.intersects(rect) }) else { return nil }
            return await ScreenCapture.capture(rect, on: screen)
        case let .window(windowID, part):
            guard let frame = frame(of: windowID), let image = await ScreenCapture.captureWindow(windowID) else { return nil }
            let scale = CGFloat(image.width) / max(frame.width, 1)
            return ScreenCapture.crop(image, to: part, scale: scale)
        }
    }

    /// A window's frame from the top left of the main display; nil when it is gone.
    static func frame(of windowID: CGWindowID) -> CGRect? {
        guard let list = CGWindowListCopyWindowInfo([.optionIncludingWindow], windowID) as? [[String: Any]],
              let bounds = list.first?[kCGWindowBounds as String] as? [String: CGFloat]
        else { return nil }
        return CGRect(x: bounds["X"] ?? 0, y: bounds["Y"] ?? 0, width: bounds["Width"] ?? 0, height: bounds["Height"] ?? 0)
    }

    private static func owner(of windowID: CGWindowID) -> String? {
        guard let list = CGWindowListCopyWindowInfo([.optionIncludingWindow], windowID) as? [[String: Any]],
              let pid = list.first?[kCGWindowOwnerPID as String] as? pid_t
        else { return nil }
        return NSRunningApplication(processIdentifier: pid)?.bundleIdentifier
    }

    /// A coarse picture of the area, for areas without text.
    private static func fingerprint(of image: CGImage) -> Data? {
        let size = 16
        guard let context = CGContext(data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: size,
                                      space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue)
        else { return nil }
        context.draw(image, in: CGRect(x: 0, y: 0, width: size, height: size))
        guard let data = context.data else { return nil }
        // Quantised, so noise does not count as a change.
        return Data(UnsafeBufferPointer(start: data.assumingMemoryBound(to: UInt8.self), count: size * size).map { $0 / 32 })
    }
}
