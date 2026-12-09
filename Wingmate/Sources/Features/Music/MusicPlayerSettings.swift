import AppKit
import SwiftUI

/// Where the Music module reads from, and its extras (spec MU-11…MU-15).
enum MusicSource: String, CaseIterable, Identifiable, Sendable {
    case automatic, spotifyOnly

    var id: String { rawValue }
    var title: String { self == .automatic ? "Automatic" : "Spotify only" }
}

/// The live bars beside the cover (spec MU-15).
enum MusicBars: String, CaseIterable, Identifiable, Sendable {
    case live, simple, off

    var id: String { rawValue }
    var title: String {
        switch self {
        case .live: "Live"
        case .simple: "Simple"
        case .off: "Off"
        }
    }
}

@MainActor
@Observable
final class MusicPlayerSettings {
    static let shared = MusicPlayerSettings()

    var source: MusicSource { didSet { defaults.set(source.rawValue, forKey: "musicSource") } }
    /// Opened when nothing plays; nil: the one that played last (spec MU-13).
    var preferredPlayer: String? { didSet { defaults.set(preferredPlayer, forKey: "musicPreferredPlayer") } }
    /// The player that played last in this run.
    var lastPlayer: String?
    /// Lyrics from lrclib.net; off by default, it uses the network (spec MU-14).
    var showsLyrics: Bool { didSet { defaults.set(showsLyrics, forKey: "musicLyrics") } }
    var bars: MusicBars { didSet { defaults.set(bars.rawValue, forKey: "musicBars") } }

    @ObservationIgnored private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        source = MusicSource(rawValue: defaults.string(forKey: "musicSource") ?? "") ?? .automatic
        preferredPlayer = defaults.string(forKey: "musicPreferredPlayer")
        showsLyrics = defaults.bool(forKey: "musicLyrics")
        bars = MusicBars(rawValue: defaults.string(forKey: "musicBars") ?? "") ?? .live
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

/// Settings › Modules › Music: source, player, lyrics, bars (spec MU-11…MU-15).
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
        Toggle("Lyrics", isOn: $settings.showsLyrics)
            .help("Looks the lyrics up on lrclib.net: only the title, artist, album and length are sent")
        Picker("Bars beside the cover", selection: $settings.bars) {
            ForEach(MusicBars.allCases) { Text($0.title).tag($0) }
        }
    }
}
