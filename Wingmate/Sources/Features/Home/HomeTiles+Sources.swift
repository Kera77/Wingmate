import AppKit
import SwiftUI

/// Each AI app's session and weekly limit, side by side (spec HT-75): Claude, ChatGPT and Gemini.
struct AIAppsTileContent: View {
    var usage: ClaudeUsageService
    let isLarge: Bool

    var body: some View {
        let rows = AIProvider.allCases.filter { usage.session(of: $0) != nil || Self.weekly(of: $0, in: usage) != nil }
        VStack(alignment: .leading, spacing: isLarge ? 10 : 6) {
            if rows.isEmpty {
                TileEmptyView(title: "AI apps", text: "No usage loaded")
            }
            ForEach(rows, id: \.self) { provider in
                VStack(alignment: .leading, spacing: 3) {
                    Text(provider.title).font(.notch(size: 11, weight: .semibold))
                    HStack(spacing: 10) {
                        // Gemini has only a weekly window (spec AI-49).
                        meter(provider == .gemini ? nil : usage.session(of: provider), title: "Session")
                        meter(Self.weekly(of: provider, in: usage), title: "Week")
                    }
                }
            }
            if isLarge { Spacer(minLength: 0) }
        }
        .frame(maxHeight: .infinity, alignment: isLarge ? .top : .center)
    }

    /// Claude's weekly limit of the shown account, ChatGPT's weekly window (spec CL-20).
    static func weekly(of provider: AIProvider, in usage: ClaudeUsageService) -> UsageLimit? {
        switch provider {
        case .claude: AITileContent.weekly(in: usage.limits)
        case .gemini: usage.session(of: .gemini)
        default: usage.gptLimits.first(where: \.isWeekly)
        }
    }

    private func meter(_ limit: UsageLimit?, title: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 4) {
                Text(title).font(.notch(size: 9.5)).foregroundStyle(.secondary)
                Spacer(minLength: 2)
                Text(limit.map { "\(Int($0.utilization.rounded()))%" } ?? "—")
                    .font(.notch(size: 10.5, weight: .semibold))
                    .monospacedDigit()
                    .usageWarning(limit?.level ?? .normal)
            }
            StatsBar(fraction: (limit?.utilization ?? 0) / 100, color: AITileContent.color(limit))
            if isLarge, let reset = limit?.resetsAt {
                Text("Resets " + AITileContent.resetText(reset)).font(.notch(size: 8.5)).foregroundStyle(.secondary).lineLimit(1)
            }
        }
        .frame(maxWidth: .infinity)
    }
}

/// The folder the Files tile shows, picked from its right-click menu (spec HT-77).
enum TrayTileSource: Hashable, Sendable {
    case tray
    case downloads
    case screenshots
    case folder(UUID)

    var saved: String {
        switch self {
        case .tray: "tray"
        case .downloads: "downloads"
        case .screenshots: "screenshots"
        case .folder(let id): id.uuidString
        }
    }

    init(saved: String) {
        switch saved {
        case "downloads": self = .downloads
        case "screenshots": self = .screenshots
        default: self = UUID(uuidString: saved).map(Self.folder) ?? .tray
        }
    }

    static var downloadsFolder: URL {
        FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Downloads", isDirectory: true)
    }

    @MainActor
    func title(in tray: TrayStore) -> String {
        switch self {
        case .tray: "Tray"
        case .downloads: "Downloads"
        case .screenshots: "Screenshots"
        case .folder(let id): tray.folders.first { $0.id == id }?.name ?? "Folder"
        }
    }
}

/// The Files tile: the newest files of the picked folder, more of them the larger it is (spec HT-77).
struct TrayTileContent: View {
    var tray: TrayStore
    var settings: HomeTileSettings
    let size: TileSize

    @State private var files: [URL] = []

    var body: some View {
        let source = settings.traySource
        let shown = source == .tray ? tray.trayFiles.map(\.url) : files
        let limit = size.rows > 1 ? 8 : size.columns > 1 ? 4 : 1
        VStack(alignment: .leading, spacing: 4) {
            if size.rows > 1 {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 4), spacing: 6) {
                    ForEach(Array(shown.prefix(limit)), id: \.self) { icon($0, side: 40) }
                }
                Spacer(minLength: 0)
            } else {
                HStack(spacing: 4) {
                    ForEach(Array(shown.prefix(limit)), id: \.self) { icon($0, side: 30) }
                }
            }
            TileValueView(
                title: source.title(in: tray), value: "\(shown.count)",
                detail: shown.isEmpty ? (source == .tray ? "Drop files on the notch" : "Empty") : shown.count == 1 ? "file" : "files"
            )
        }
        .frame(maxHeight: .infinity, alignment: .top)
        .task(id: source) { await load(source) }
    }

    private func icon(_ url: URL, side: CGFloat) -> some View {
        Image(nsImage: NSWorkspace.shared.icon(forFile: url.path))
            .resizable()
            .scaledToFit()
            .frame(width: side, height: side)
            .help(url.lastPathComponent)
    }

    /// A folder's files are read off the main thread, once per pick and showing (spec RF).
    private func load(_ source: TrayTileSource) async {
        let folder: URL? = switch source {
        case .tray: nil
        case .downloads: TrayTileSource.downloadsFolder
        case .screenshots: ScreenshotFiles.folder
        case .folder(let id): tray.folders.first { $0.id == id }.flatMap(tray.url(of:))
        }
        guard let folder else { return files = [] }
        let found = await Task.detached(priority: .utility) { TrayStore.newestFiles(in: folder) }.value
        if !Task.isCancelled { files = found }
    }
}

/// The Files tile's right-click menu: which folder it shows (spec HT-77).
struct TrayTileSourceMenu: View {
    var tray: TrayStore
    var settings: HomeTileSettings

    var body: some View {
        Menu("Show Folder") {
            choice(.tray)
            choice(.downloads)
            choice(.screenshots)
            if !tray.folders.isEmpty {
                Divider()
                ForEach(tray.folders) { folder in choice(.folder(folder.id)) }
            }
        }
    }

    private func choice(_ source: TrayTileSource) -> some View {
        Toggle(source.title(in: tray), isOn: Binding(
            get: { settings.traySource == source },
            set: { if $0 { settings.traySource = source } }
        ))
    }
}
