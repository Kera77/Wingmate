import AppKit
import SwiftUI

/// Taps the playing app while it plays and live bars are chosen (spec MU-15); nothing otherwise.
@MainActor
final class MusicBarsMeter {
    static let shared = MusicBarsMeter()

    private(set) var meter: BandMeter?
    private var tap: AnyObject?
    private var followed: String?

    /// Called on every change of what plays; retries while the player's sound process is missing.
    func follow(_ playing: NowPlaying?) {
        let wanted = playing?.isPlaying == true && MusicPlayerSettings.shared.bars == .live
            && !ProcessInfo.processInfo.isLowPowerModeEnabled
        let appID = wanted ? playing?.appID ?? "com.spotify.client" : nil
        guard appID != followed || (appID != nil && tap == nil) else { return }
        followed = appID
        tap = nil
        meter = nil
        guard let appID, #available(macOS 14.2, *) else { return }
        let processes = AudioProcesses.objects(ofApp: appID, in: AudioProcesses.list())
        guard !processes.isEmpty, let output = SoundOutputs.current.flatMap(SoundOutputs.uid) else { return }
        let meter = BandMeter()
        tap = ProcessTap(processes: processes, mutes: false, outputUID: output) { input, _ in meter.feed(input) }
        if tap != nil { self.meter = meter }
    }

    /// 0…1 per band, or nil while nothing real is heard (no tap, no permission, silence).
    var levels: [Double]? {
        guard let meter else { return nil }
        let rms = meter.current
        let weights = SIMD4<Float>(3, 5, 8, 14)
        let scaled = (rms * weights).squareRoot()
        guard scaled.sum() > 0.01 else { return nil }
        let defaults = UserDefaults.standard
        if !defaults.bool(forKey: Permission.audioHeardKey) { defaults.set(true, forKey: Permission.audioHeardKey) }
        return (0..<4).map { Double(min(1, scaled[$0])) }
    }
}

/// Four small bars on the cover's right edge (spec MU-15): live levels, or a simple animation
/// when no live sound is available. Drawn at most 20 times a second, only while playing.
struct MusicBarsView: View {
    let isPlaying: Bool

    var body: some View {
        if isPlaying, MusicPlayerSettings.shared.bars != .off, !ProcessInfo.processInfo.isLowPowerModeEnabled {
            TimelineView(.animation(minimumInterval: 1.0 / 20)) { context in
                bars(MusicBarsMeter.shared.levels ?? Self.simple(at: context.date))
            }
            .allowsHitTesting(false)
        }
    }

    private func bars(_ levels: [Double]) -> some View {
        HStack(alignment: .bottom, spacing: 1) {
            ForEach(levels.indices, id: \.self) { index in
                Capsule().fill(.white).frame(width: 1.5, height: 2 + 6 * levels[index])
            }
        }
        .frame(height: 8, alignment: .bottom)
        .padding(1.5)
        .background(RoundedRectangle(cornerRadius: 2).fill(.black.opacity(0.55)))
    }

    nonisolated static func simple(at date: Date) -> [Double] {
        let time = date.timeIntervalSinceReferenceDate
        return [5.1, 7.3, 6.2, 8.7].enumerated().map { index, speed in
            0.5 + 0.45 * sin(time * speed + Double(index) * 1.7)
        }
    }
}
