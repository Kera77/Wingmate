import Foundation
import SwiftUI

/// A track's lyrics, from lrclib.net (spec MU-14). Only the title, artist, album and length are sent.
struct Lyrics: Codable, Equatable, Sendable {
    struct Line: Codable, Equatable, Sendable {
        /// Seconds; nil in plain lyrics.
        let time: Double?
        let text: String
    }

    let lines: [Line]
    var isSynced: Bool { lines.first?.time != nil }

    /// "[01:02.34] words" lines; anything else is left out.
    nonisolated static func parseLRC(_ text: String) -> [Line] {
        text.split(whereSeparator: \.isNewline).compactMap { raw in
            let line = String(raw)
            guard line.hasPrefix("["), let close = line.firstIndex(of: "]") else { return nil }
            let stamp = line[line.index(after: line.startIndex)..<close].split(separator: ":")
            guard stamp.count == 2, let minutes = Double(stamp[0]), let seconds = Double(stamp[1]) else { return nil }
            return Line(time: minutes * 60 + seconds, text: line[line.index(after: close)...].trimmingCharacters(in: .whitespaces))
        }
    }

    /// The line sung at `position`: the last one started.
    func currentIndex(at position: Double) -> Int? {
        lines.lastIndex { ($0.time ?? .infinity) <= position }
    }
}

@MainActor
@Observable
final class LyricsService {
    static let shared = LyricsService()

    enum State: Equatable {
        case idle, loading, notFound
        case found(Lyrics)
    }

    private(set) var state: State = .idle
    @ObservationIgnored private var track: String?
    @ObservationIgnored private var task: Task<Void, Never>?

    private static var folder: URL {
        let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSTemporaryDirectory())
        return support.appendingPathComponent("Wingmate/Lyrics")
    }

    func load(for playing: NowPlaying) {
        guard MusicPlayerSettings.shared.showsLyrics, playing.trackID != track else { return }
        track = playing.trackID
        task?.cancel()
        let cached = Self.folder.appendingPathComponent(Self.cacheName(playing))
        if let data = try? Data(contentsOf: cached), let lyrics = try? JSONDecoder().decode(Lyrics.self, from: data) {
            state = .found(lyrics)
            return
        }
        state = .loading
        task = Task { [weak self] in
            let lyrics = await Self.fetch(playing)
            guard !Task.isCancelled, let self, self.track == playing.trackID else { return }
            DiagnosticsLog.append("music", lyrics == nil ? "lyrics not found" : "lyrics found")
            if let lyrics {
                self.state = .found(lyrics)
                Self.store(lyrics, at: cached)
            } else {
                self.state = .notFound
            }
        }
    }

    /// Stable across launches, unlike hashValue.
    nonisolated static func cacheName(_ playing: NowPlaying) -> String {
        let text = "\(playing.artist)|\(playing.title)".lowercased()
        let sum = text.unicodeScalars.reduce(UInt64(1_469_598_103_934_665_603)) { ($0 ^ UInt64($1.value)) &* 1_099_511_628_211 }
        return String(sum, radix: 16) + ".json"
    }

    private static func fetch(_ playing: NowPlaying) async -> Lyrics? {
        var components = URLComponents(string: "https://lrclib.net/api/get")
        components?.queryItems = [
            URLQueryItem(name: "track_name", value: playing.title), URLQueryItem(name: "artist_name", value: playing.artist),
            URLQueryItem(name: "album_name", value: playing.album),
            URLQueryItem(name: "duration", value: String(Int(playing.duration.rounded())))
        ]
        guard let url = components?.url else { return nil }
        var request = URLRequest(url: url, timeoutInterval: 10)
        request.setValue("Wingmate (macOS)", forHTTPHeaderField: "User-Agent")
        guard let (data, response) = try? await URLSession.shared.data(for: request),
              (response as? HTTPURLResponse)?.statusCode == 200,
              let json = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] else { return nil }
        if let synced = json["syncedLyrics"] as? String {
            let lines = Lyrics.parseLRC(synced)
            if !lines.isEmpty { return Lyrics(lines: lines) }
        }
        guard let plain = json["plainLyrics"] as? String, !plain.isEmpty else { return nil }
        return Lyrics(lines: plain.components(separatedBy: .newlines).map { Lyrics.Line(time: nil, text: $0) })
    }

    /// The newest 200 tracks are kept.
    private static func store(_ lyrics: Lyrics, at url: URL) {
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try? JSONEncoder().encode(lyrics).write(to: url, options: .atomic)
        let keys: [URLResourceKey] = [.contentModificationDateKey]
        let files = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: keys)) ?? []
        guard files.count > 200 else { return }
        let sorted = files.sorted {
            let first = (try? $0.resourceValues(forKeys: Set(keys)).contentModificationDate) ?? .distantPast
            let second = (try? $1.resourceValues(forKeys: Set(keys)).contentModificationDate) ?? .distantPast
            return first < second
        }
        sorted.prefix(files.count - 200).forEach { try? FileManager.default.removeItem(at: $0) }
    }
}

/// The cover, or the lyrics in its place, with a button between them (spec MU-14).
struct MusicCoverOrLyrics: View {
    var service: MusicService
    let playing: NowPlaying
    let side: CGFloat
    @State private var showsLyrics = false
    var settings = MusicPlayerSettings.shared
    var lyrics = LyricsService.shared

    var body: some View {
        ZStack(alignment: .bottomTrailing) {
            if showsLyrics, settings.showsLyrics {
                lyricsView.frame(width: side * 1.6, height: side)
            } else {
                Button { MusicPlayerSettings.openApp(of: playing) } label: {
                    MusicArtwork(image: service.artwork, cornerRadius: AppleStyle.corner(10))
                        .frame(width: side, height: side)
                        .shadow(color: service.tint.color.opacity(0.35), radius: 12)
                }
                .buttonStyle(.notch)
                .help("Show the player")
            }
            if settings.showsLyrics {
                Button { showsLyrics.toggle() } label: {
                    Image(systemName: "quote.bubble")
                        .font(.notch(size: 11, weight: .semibold))
                        .foregroundStyle(showsLyrics ? service.tint.color : .white)
                        .padding(5)
                        .background(Circle().fill(Color.black.opacity(0.55)))
                }
                .buttonStyle(.notch)
                .help(showsLyrics ? "Show the cover" : "Show the lyrics")
                .padding(4)
            }
        }
        .onAppear { lyrics.load(for: playing) }
        .onChange(of: playing.trackID) { _, _ in lyrics.load(for: playing) }
        .onChange(of: settings.showsLyrics) { _, _ in lyrics.load(for: playing) }
    }

    @ViewBuilder private var lyricsView: some View {
        switch lyrics.state {
        case .found(let found):
            TimelineView(.periodic(from: .now, by: 0.5)) { context in
                let current = found.currentIndex(at: service.position(at: context.date))
                ScrollViewReader { reader in
                    ScrollView {
                        VStack(alignment: .leading, spacing: 4) {
                            ForEach(Array(found.lines.enumerated()), id: \.offset) { index, line in
                                Text(line.text.isEmpty ? " " : line.text)
                                    .font(.notch(size: 12, weight: index == current ? .bold : .regular))
                                    .foregroundStyle(index == current || !found.isSynced ? .white : Color.white.level(0.45))
                                    .id(index)
                                    .onTapGesture { if let time = line.time { service.seek(to: time) } }
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .scrollIndicators(.never)
                    .onChange(of: current) { _, index in
                        guard let index else { return }
                        withAnimation(.smooth) { reader.scrollTo(index, anchor: .center) }
                    }
                }
            }
        case .loading:
            ProgressView().controlSize(.small)
        default:
            Text("No lyrics found").font(.notch(size: 12)).foregroundStyle(Color.white.level(0.5))
        }
    }
}
