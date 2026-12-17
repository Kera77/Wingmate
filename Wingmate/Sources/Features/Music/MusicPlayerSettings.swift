import AppKit
import SwiftUI

/// Where the Music module reads from (spec MU-11, MU-13).
enum MusicSource: String, CaseIterable, Identifiable, Sendable {
    case automatic, spotifyOnly

    var id: String { rawValue }
    var title: String { self == .automatic ? "Automatic" : "Spotify only" }
}

@MainActor
@Observable
final class MusicPlayerSettings {
    static let shared = MusicPlayerSettings()

    var source: MusicSource { didSet { defaults.set(source.rawValue, forKey: "musicSource") } }
    /// Opened when nothing plays; nil: the one that played last (spec MU-13).
    var preferredPlayer: String? { didSet { defaults.set(preferredPlayer, forKey: "musicPreferredPlayer") } }
    /// No covers: bars in their place, and the tint's colour around them (spec MU-23).
    var isMonochrome: Bool { didSet { defaults.set(isMonochrome, forKey: "musicMonochrome") } }
    /// The player that played last in this run.
    var lastPlayer: String?

    @ObservationIgnored private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        source = MusicSource(rawValue: defaults.string(forKey: "musicSource") ?? "") ?? .automatic
        preferredPlayer = defaults.string(forKey: "musicPreferredPlayer")
        isMonochrome = defaults.bool(forKey: "musicMonochrome")
    }

    /// The players offered: those installed of the usual ones.
    static let knownPlayers = [
        "com.spotify.client", "com.apple.Music", "com.apple.podcasts", "com.tidal.desktop", "com.deezer.deezer-desktop"
    ]

    static func name(of identifier: String) -> String {
        NSWorkspace.shared.urlForApplication(withBundleIdentifier: identifier)
            .map { FileManager.default.displayName(atPath: $0.path).replacingOccurrences(of: ".app", with: "") } ?? identifier
    }

    var playerName: String { Self.name(of: preferredPlayer ?? lastPlayer ?? SpotifyClient.bundleID) }

    /// Brings the playing app forward: Spotify, or the player the system names.
    static func openApp(of playing: NowPlaying) {
        guard let identifier = playing.appID else { return SpotifyClient.open() }
        guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: identifier) else { return }
        NSWorkspace.shared.openApplication(at: url, configuration: NSWorkspace.OpenConfiguration())
    }

    /// Opens the chosen player without starting playback (spec MU-13).
    func openPlayer() {
        let identifier = preferredPlayer ?? lastPlayer ?? SpotifyClient.bundleID
        guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: identifier) else { return }
        NSWorkspace.shared.openApplication(at: url, configuration: NSWorkspace.OpenConfiguration())
    }
}

/// Settings › Modules › Music: source and player (spec MU-11, MU-13).
struct MusicPlayerOptions: View {
    @Bindable var settings = MusicPlayerSettings.shared

    var body: some View {
        Picker("Source", selection: $settings.source) {
            ForEach(MusicSource.allCases) { Text($0.title).tag($0) }
        }
        .help("Automatic: whatever plays on the Mac (Music, Spotify, a browser…). Spotify only: as before.")
        Picker("Open when nothing plays", selection: $settings.preferredPlayer) {
            Text("The last one").tag(String?.none)
            ForEach(MusicPlayerSettings.knownPlayers.filter { NSWorkspace.shared.urlForApplication(withBundleIdentifier: $0) != nil },
                    id: \.self) { Text(MusicPlayerSettings.name(of: $0)).tag(Optional($0)) }
        }
    }
}
