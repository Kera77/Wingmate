import SwiftUI

/// The AI Usage, AI and Batteries tiles (spec HT-14).
struct AITileContent: View {
    let tile: HomeTile
    let services: HomeTileServices
    let size: TileSize

    @Environment(\.openTilePart) private var openPart

    var body: some View {
        switch tile {
        case .fiveHour: ring(services.usage.session, title: "5-hour", other: (Self.weekly(in: services.usage.limits), "Weekly"))
        case .weekly: ring(Self.weekly(in: services.usage.limits), title: "Weekly", other: (services.usage.session, "5-hour"))
        case .limits: limits
        case .aiApps: AIAppsTileContent(usage: services.usage, isLarge: size.rows > 1)
        case .chat: chat
        case .ask: ask
        case .claudeSessions: sessions
        case .batteryMac: macBattery
        default: devices
        }
    }

    /// The weekly limit among the usage limits (its id starts with "seven_day").
    nonisolated static func weekly(in limits: [UsageLimit]) -> UsageLimit? {
        // The current response names it by its title only, "Weekly (7 day)" (spec HT-48).
        limits.first { $0.id == "seven_day" } ?? limits.first { $0.title.hasPrefix("Weekly") }
            ?? limits.first { $0.id.hasPrefix("seven_day") }
    }

    /// Wide: the other limit as a bar beside the ring (spec HT-58).
    private func ring(_ limit: UsageLimit?, title: String, other: (UsageLimit?, String)) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            aiName
            HStack(spacing: 12) {
                ring(limit, title: title)
                if size.columns > 1 { bar(other.0, title: other.1).frame(maxWidth: .infinity) }
            }
        }
    }

    /// Which AI the numbers are of (spec HT-87): these tiles show Claude's account.
    private var aiName: some View {
        Text(AIProvider.claude.title).font(.notch(size: 10, weight: .semibold)).lineLimit(1)
    }

    private func ring(_ limit: UsageLimit?, title: String) -> some View {
        let share = (limit?.utilization ?? 0) / 100
        return HStack(spacing: 8) {
            ZStack {
                Circle().stroke(Color.white.opacity(0.15), lineWidth: 5)
                Circle()
                    .trim(from: 0, to: min(max(share, 0), 1))
                    .stroke(Self.color(limit), style: StrokeStyle(lineWidth: 5, lineCap: .round))
                    .rotationEffect(.degrees(-90))
            }
            .frame(width: 34, height: 34)
            TileValueView(
                title: title, value: limit.map { "\(Int($0.utilization.rounded()))%" } ?? "—",
                detail: limit?.resetsAt.map { "Resets " + Self.resetText($0) }
            )
        }
    }

    /// Large: every limit of the account, not only the two (spec HT-58).
    private var limits: some View {
        VStack(alignment: .leading, spacing: 6) {
            // One row: the name on the first bar, there is no room for a line of its own.
            if size.rows > 1 { aiName }
            bar(services.usage.session, title: size.rows > 1 ? "5-hour" : "Claude · 5-hour")
            bar(Self.weekly(in: services.usage.limits), title: "Weekly")
            if size.rows > 1 {
                let shown = Set([services.usage.session?.id, Self.weekly(in: services.usage.limits)?.id].compactMap { $0 })
                ForEach(services.usage.limits.filter { !shown.contains($0.id) }.prefix(3)) { limit in
                    bar(limit, title: limit.title)
                }
                Spacer(minLength: 0)
            }
        }
        .frame(maxHeight: .infinity, alignment: size.rows > 1 ? .top : .center)
    }

    private func bar(_ limit: UsageLimit?, title: String) -> some View {
        let share = (limit?.utilization ?? 0) / 100
        return VStack(alignment: .leading, spacing: 2) {
            HStack {
                Text(title).font(.notch(size: 10, weight: .medium)).foregroundStyle(.secondary)
                Spacer()
                Text(limit.map { "\(Int($0.utilization.rounded()))%" } ?? "—").font(.notch(size: 11, weight: .semibold)).monospacedDigit()
                    .usageWarning(limit?.level ?? .normal)
            }
            StatsBar(fraction: share, color: Self.color(limit))
            if let reset = limit?.resetsAt {
                Text("Resets " + Self.resetText(reset)).font(.notch(size: 9)).foregroundStyle(.secondary)
            }
        }
    }

    /// Blue, orange from 70 %, red from 90 %, as in the module (spec HT-50).
    static func color(_ limit: UsageLimit?) -> Color {
        NotchIndicatorView.color(for: limit?.level ?? .normal)
    }

    static func resetText(_ date: Date) -> String {
        Calendar.current.isDateInToday(date)
            ? date.formatted(date: .omitted, time: .shortened)
            : date.formatted(.dateTime.weekday().hour().minute())
    }

    private var chat: some View {
        let selected = services.chat.selected
        let last = selected?.messages.last?.text ?? ""
        return VStack(alignment: .leading, spacing: 2) {
            Text(selected?.title ?? "AI").font(.notch(size: 11, weight: .semibold)).lineLimit(1)
            // Large: more of the last answer (spec HT-58).
            Text(services.chat.isWorking ? "Working…"
                 : size.rows > 1 ? (last.isEmpty ? "Ask anything" : last) : FeaturePreview.line(of: last, fallback: "Ask anything"))
                .font(.notch(size: 10))
                .foregroundStyle(.secondary)
                .lineLimit(size.rows > 1 ? 12 : 2)
        }
        .frame(maxHeight: .infinity, alignment: size.rows > 1 ? .top : .bottom)
    }

    private var ask: some View {
        VStack(alignment: .leading, spacing: 8) {
            QuickFieldTile(title: "Ask \(services.chat.provider.title)", placeholder: "Ask anything…") { question in
                services.chat.draft = question
                services.chat.send()
                openPart(.ask, .claudeChat)
            }
            // Large: the last answer under the field (spec HT-58).
            if size.rows > 1 { chat }
        }
        .frame(maxHeight: .infinity, alignment: .top)
    }

    /// The two latest Claude Code sessions and their state (spec CS-1).
    private var sessions: some View {
        let shown = services.sessions.sessions.prefix(size.rows > 1 ? size.rows * 4 : 2)
        return VStack(alignment: .leading, spacing: 3) {
            if shown.isEmpty {
                TileEmptyView(title: "Sessions", text: "No Claude Code sessions")
            } else {
                ForEach(Array(shown)) { session in
                    HStack(spacing: 6) {
                        Text(session.project).font(.notch(size: 11, weight: .semibold)).lineLimit(1)
                        Spacer(minLength: 4)
                        Text(session.state.title)
                            .font(.notch(size: 10, weight: .medium))
                            .foregroundStyle([.working, .asks, .needsYou].contains(session.state) ? Color.orange
                                : session.state == .finished ? Theme.green : .secondary)
                    }
                }
            }
            if size.rows > 1 { Spacer(minLength: 0) }
        }
        .frame(maxHeight: .infinity, alignment: size.rows > 1 ? .top : .center)
    }

    private var macBattery: some View {
        let mac = services.battery.devices.first { $0.kind == .mac }
        let color: Color = (mac?.isLow ?? false) ? Theme.red : (mac?.isCharging ?? false) ? Theme.green : .white
        return VStack(alignment: .leading, spacing: 4) {
            TileValueView(
                title: "Mac", value: mac.map { "\($0.level)%" } ?? "—",
                detail: mac.map { $0.isCharging ? "Charging" : "On battery" } ?? "No battery",
                color: color
            )
            // Wide: the level as a bar (spec HT-58).
            if size.columns > 1, let mac {
                StatsBar(fraction: Double(mac.level) / 100, color: mac.isLow ? Theme.red : Theme.green)
            }
        }
    }

    /// Every device with a battery, the Mac first (spec HT-78); large: a bar for each.
    private var devices: some View {
        let all = services.battery.devices.filter { $0.kind == .mac } + services.battery.devices.filter { $0.kind != .mac }
        let devices = all.prefix(size.rows > 1 ? 6 : 4)
        return VStack(alignment: .leading, spacing: size.rows > 1 ? 6 : 3) {
            if devices.isEmpty {
                TileEmptyView(title: "Devices", text: "No device found")
            }
            ForEach(Array(devices)) { device in
                TileRow(text: device.name, note: "\(device.level)%") {
                    BatteryDeviceIcon(kind: device.kind, size: 11, color: device.isLow ? Theme.red : .white)
                }
                if size.rows > 1 {
                    let color: Color = device.isLow ? Theme.red : device.isCharging ? Theme.green : .white
                    StatsBar(fraction: Double(device.level) / 100, color: color)
                }
            }
            Spacer(minLength: 0)
        }
        .frame(maxHeight: .infinity, alignment: .top)
    }
}

/// The Tray and Music tiles (spec HT-14).
struct MediaTileContent: View {
    let tile: HomeTile
    let services: HomeTileServices
    let size: TileSize

    var body: some View {
        if tile.feature == .tray {
            TrayTileContent(tray: services.tray, settings: .shared, size: size)
        } else if let playing = services.music.nowPlaying {
            nowPlaying(playing)
        } else {
            TileEmptyView(title: "Music", text: "Nothing playing")
        }
    }

    @ViewBuilder
    private func nowPlaying(_ playing: NowPlaying) -> some View {
        let music = services.music
        switch size {
        case .small:
            VStack(alignment: .leading, spacing: 4) {
                MusicArtwork(image: music.artwork, isPlaying: playing.isPlaying, cornerRadius: Theme.Radius.medium)
                    .frame(width: 44, height: 44)
                Text(playing.title).font(.notch(size: 11, weight: .semibold)).lineLimit(1)
            }
        case .wide:
            HStack(spacing: 8) {
                MusicArtwork(image: music.artwork, isPlaying: playing.isPlaying, cornerRadius: Theme.Radius.medium)
                    .frame(width: 52, height: 52)
                titles(playing)
                Spacer(minLength: 2)
                controls(playing)
            }
        default:
            VStack(alignment: .leading, spacing: 6) {
                MusicArtwork(image: music.artwork, isPlaying: playing.isPlaying, cornerRadius: Theme.Radius.large)
                    .frame(width: 92, height: 92)
                titles(playing)
                TimelineView(.periodic(from: .now, by: 1)) { context in
                    StatsBar(fraction: music.progress(at: context.date), color: music.shownTint)
                }
                controls(playing)
            }
        }
    }

    private func titles(_ playing: NowPlaying) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(playing.title).font(.notch(size: 12, weight: .semibold)).lineLimit(1)
            Text(playing.artist).font(.notch(size: 10)).foregroundStyle(.secondary).lineLimit(1)
        }
    }

    private func controls(_ playing: NowPlaying) -> some View {
        HStack(spacing: 6) {
            TileButton(symbol: playing.isPlaying ? "pause.fill" : "play.fill", help: playing.isPlaying ? "Pause" : "Play") {
                services.music.playPause()
            }
            TileButton(symbol: "forward.fill", help: "Next") { services.music.next() }
        }
    }
}
