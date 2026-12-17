import SwiftUI

/// The System tiles: each reading on its own, and the top processes (spec HT-14).
struct StatsTileContent: View {
    let tile: HomeTile
    var stats: StatsService
    let size: TileSize

    /// The single readings take a second column when wide (spec HT-58).
    private static let readings: Set<HomeTile> = [.cpu, .memory, .swap, .network, .disk, .macBattery]

    var body: some View {
        if size.columns > 1, Self.readings.contains(tile) {
            HStack(alignment: .bottom, spacing: 12) {
                reading.frame(maxWidth: .infinity, alignment: .leading)
                wideExtra.frame(maxWidth: .infinity, alignment: .leading)
            }
        } else {
            reading
        }
    }

    /// What the second column shows (spec HT-58).
    @ViewBuilder private var wideExtra: some View {
        let snapshot = stats.snapshot
        switch tile {
        case .cpu:
            StatsSparkline(values: stats.cpuHistory, top: 1, color: Theme.blue).frame(height: 40)
        case .network:
            VStack(spacing: 4) {
                StatsSparkline(values: stats.downloadHistory, top: max(stats.downloadHistory.max() ?? 1, 1), color: Theme.blue)
                StatsSparkline(values: stats.uploadHistory, top: max(stats.uploadHistory.max() ?? 1, 1), color: Theme.green)
            }
            .frame(height: 40)
        case .memory, .swap:
            VStack(alignment: .leading, spacing: 2) {
                Text("Swap " + (snapshot.memory.map { StatsFormat.bytes(Double($0.swapUsed)) } ?? "—")).font(.notch(size: 10.5))
                Text("Pressure " + Self.pressureName(snapshot.memory?.pressure))
                    .font(.notch(size: 10.5))
                    .foregroundStyle(Self.pressureColor(snapshot.memory?.pressure))
                Text(snapshot.memory.map { "\(StatsFormat.bytes(Double($0.used))) of \(StatsFormat.bytes(Double($0.total)))" } ?? "")
                    .font(.notch(size: 10)).foregroundStyle(.secondary)
            }
        case .disk:
            if let disk = snapshot.disk {
                VStack(alignment: .leading, spacing: 2) {
                    Text("of " + StatsFormat.bytes(Double(disk.total))).font(.notch(size: 10.5))
                    Text(StatsFormat.bytes(Double(disk.total - disk.free)) + " used").font(.notch(size: 10)).foregroundStyle(.secondary)
                }
            }
        default:
            if let battery = snapshot.battery, let left = battery.minutesLeft {
                TileValueView(title: battery.isCharging ? "Until full" : "Left", value: StatsFormat.minutes(left))
            }
        }
    }

    static func pressureName(_ pressure: Int?) -> String {
        switch pressure ?? 1 {
        case 4...: "Critical"
        case 2...: "Warning"
        default: "Normal"
        }
    }

    @ViewBuilder private var reading: some View {
        let snapshot = stats.snapshot
        switch tile {
        case .cpu:
            VStack(alignment: .leading, spacing: 4) {
                TileValueView(title: "CPU", value: StatsFormat.percent(snapshot.cpu), color: StatsSlot.color(for: snapshot.cpu))
                StatsSparkline(values: stats.cpuHistory, top: 1, color: Theme.blue).frame(height: 18)
            }
        case .memory:
            VStack(alignment: .leading, spacing: 4) {
                TileValueView(
                    title: "Memory", value: StatsFormat.percent(snapshot.memoryShare),
                    detail: snapshot.memory.map { "\(StatsFormat.bytes(Double($0.used))) of \(StatsFormat.bytes(Double($0.total)))" }
                )
                // The pressure's colour, as in the module (spec HT-50).
                StatsBar(fraction: snapshot.memoryShare, color: Self.pressureColor(snapshot.memory?.pressure))
            }
        case .swap:
            TileValueView(title: "Swap", value: snapshot.memory.map { StatsFormat.bytes(Double($0.swapUsed)) } ?? "—")
        case .network:
            VStack(alignment: .leading, spacing: 1) {
                Text("Network").font(.notch(size: 10, weight: .medium)).foregroundStyle(.secondary)
                Text("↓ " + StatsFormat.shortRate(snapshot.download))
                    .font(.notch(size: 22, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(Theme.blue)
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                Text("↑ " + StatsFormat.rate(snapshot.upload)).font(.notch(size: 10, weight: .medium)).foregroundStyle(Theme.green)
            }
        case .disk:
            diskContent(snapshot.disk)
        case .topProcesses:
            TopProcessesTileContent(stats: stats)
        default:
            batteryContent(snapshot.battery)
        }
    }

    /// Green, orange under pressure, red when critical, as the module's memory card (spec HT-50).
    static func pressureColor(_ pressure: Int?) -> Color {
        switch pressure ?? 1 {
        case 4...: Theme.red
        case 2...: .orange
        default: Theme.green
        }
    }

    @ViewBuilder
    private func diskContent(_ disk: SystemReadings.Disk?) -> some View {
        if let disk {
            let used = 1 - Double(disk.free) / Double(max(disk.total, 1))
            VStack(alignment: .leading, spacing: 4) {
                TileValueView(title: "Disk", value: StatsFormat.bytes(Double(disk.free)), detail: "free")
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .overlay(alignment: .topTrailing) { CleanButton(tile: .disk) }
                StatsBar(fraction: used, color: used > 0.95 ? Theme.red : Theme.blue)
            }
        } else {
            TileEmptyView(title: "Disk", text: "Not read yet")
        }
    }

    @ViewBuilder
    private func batteryContent(_ battery: MacBattery?) -> some View {
        if let battery {
            let state = battery.isCharging ? "Charging" : battery.isOnPower ? "On power" : "On battery"
            let left = battery.minutesLeft.map { " · " + StatsFormat.minutes($0) } ?? ""
            VStack(alignment: .leading, spacing: 4) {
                TileValueView(
                    title: "Battery", value: "\(battery.level)%", detail: state + left,
                    color: battery.level <= 20 && !battery.isOnPower ? Theme.red : battery.isCharging ? Theme.green : .white
                )
                StatsBar(fraction: Double(battery.level) / 100, color: battery.level <= 20 ? Theme.red : Theme.green)
            }
        } else {
            TileEmptyView(title: "Battery", text: "No battery")
        }
    }
}

/// The Terminal, Tools and Info tiles (spec HT-14).
struct ToolTileContent: View {
    let tile: HomeTile
    let size: TileSize

    @Environment(\.openTilePart) private var openPart

    var body: some View {
        switch tile {
        case .terminal: terminal
        case .run: RunTileContent(settings: .shared, isWide: size.columns > 1) { openPart(.run, .terminal) }
        case .timer, .stopwatch, .pomodoro: ClockToolTileContent(tile: tile, tools: .shared, isWide: size.columns > 1)
        case .quickToggles: TogglesTileContent(toggles: .shared, settings: .shared, onlyKeepAwake: false, size: size)
        case .keepAwake: TogglesTileContent(toggles: .shared, settings: .shared, onlyKeepAwake: true, size: size)
        case .cleaner: CleanerTileContent(service: .shared, isWide: size.columns > 1)
        case .shortcuts: ShortcutsTileContent(store: .shared, rows: size.rows, columns: size.columns)
        case .screenTime: ScreenTimeTileContent(size: size)
        case .search: TileValueView(title: "", value: "Search", detail: "Apps, files, notes…")
        default: TileValueView(title: "Wingmate", value: AppInfo.version, detail: "Version")
        }
    }

    private var terminal: some View {
        let store = TerminalStore.shared
        return VStack(alignment: .leading, spacing: 2) {
            Text(store.selected?.title ?? "Terminal").font(.notch(size: 12, weight: .semibold, design: .monospaced)).lineLimit(1)
            Text(store.sessions.isEmpty ? "Click to open a shell" : TerminalWing.tabs(store.sessions.count))
                .font(.notch(size: 10))
                .foregroundStyle(.secondary)
            // Large: every tab by its title (spec HT-58).
            if size.rows > 1 {
                ForEach(Array(store.sessions.prefix(7).enumerated()), id: \.offset) { _, session in
                    TileRow(text: session.title) { Image(systemName: "terminal").font(.system(size: 9)) }
                }
                Spacer(minLength: 0)
            }
        }
        .frame(maxHeight: .infinity, alignment: size.rows > 1 ? .top : .bottom)
    }
}

/// Runs the command set in the settings in the Terminal (spec HT-29).
private struct RunTileContent: View {
    var settings: HomeTileSettings
    var isWide = false
    let openTerminal: () -> Void

    var body: some View {
        let command = settings.runCommand.trimmingCharacters(in: .whitespacesAndNewlines)
        if command.isEmpty {
            TileEmptyView(title: "Run", text: "Set a command in Settings › Modules › Home")
        } else {
            HStack(alignment: .bottom) {
                // Wide: the command under its name (spec HT-58).
                TileValueView(title: "Run", value: settings.runName.isEmpty ? command : settings.runName,
                              detail: isWide && !settings.runName.isEmpty ? command : nil)
                Spacer(minLength: 2)
                TileButton(symbol: "play.fill", help: "Run \(command) in the Terminal") { run(command) }
            }
        }
    }

    private func run(_ command: String) {
        let store = TerminalStore.shared
        guard let session = store.current() ?? store.newSession() else { return }
        session.view.send(txt: command + "\n")
        openTerminal()
    }
}

/// A timer, the stopwatch or the pomodoro: its time and a start or pause button (spec HT-14).
private struct ClockToolTileContent: View {
    let tile: HomeTile
    var tools: ToolsService
    var isWide = false

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            HStack(alignment: .bottom) {
                TileValueView(title: title, value: value(at: context.date), detail: detail, color: color)
                Spacer(minLength: 2)
                // Wide: a stop or reset button too (spec HT-58).
                if isWide { TileButton(symbol: "stop.fill", help: "Reset", action: reset) }
                TileButton(symbol: isRunning ? "pause.fill" : "play.fill", help: isRunning ? "Pause" : "Start", action: startOrPause)
            }
        }
    }

    private func reset() {
        switch tile {
        case .timer: if let timer = tools.timers.first { tools.cancel(timer.id) }
        case .stopwatch: tools.resetStopwatch()
        default: tools.resetPomodoro()
        }
    }

    private var title: String {
        switch tile {
        case .timer: tools.timers.first?.title ?? "Timer"
        case .stopwatch: "Stopwatch"
        default: "Pomodoro"
        }
    }

    private var detail: String? {
        switch tile {
        case .timer: tools.timers.isEmpty ? "Not running" : nil
        case .stopwatch: tools.stopwatch.isReset ? "Not running" : nil
        default: tools.pomodoro.phase.title
        }
    }

    /// The pomodoro red in focus, green on a break, as beside the notch (spec HT-50).
    private var color: Color {
        guard tile == .pomodoro, tools.pomodoro.isRunning || tools.pomodoro.phase.isBreak else { return .white }
        return tools.pomodoro.phase.isBreak ? Theme.green : Theme.red
    }

    private var isRunning: Bool {
        switch tile {
        case .timer: tools.timers.first.map { !$0.isPaused } ?? false
        case .stopwatch: tools.stopwatch.isRunning
        default: tools.pomodoro.isRunning
        }
    }

    private func value(at now: Date) -> String {
        switch tile {
        case .timer: ClockText.text(tools.timers.first?.remaining(at: now) ?? tools.recent.first ?? 300)
        case .stopwatch: ClockText.text(tools.stopwatch.elapsed(at: now))
        default: ClockText.text(tools.pomodoro.remaining(at: now, plan: tools.settings.plan))
        }
    }

    private func startOrPause() {
        switch tile {
        case .timer:
            if let timer = tools.timers.first {
                tools.pauseOrResume(timer.id)
            } else {
                _ = tools.startTimer(tools.recent.first ?? 300)
            }
        case .stopwatch:
            tools.startOrPauseStopwatch()
        default:
            tools.startOrPausePomodoro()
        }
    }
}

/// The quick toggles that act at once, or only Keep Awake (spec HT-14).
private struct TogglesTileContent: View {
    var toggles: QuickToggleService
    var settings: ToolsSettings
    let onlyKeepAwake: Bool
    var size: TileSize = .wide

    /// Empty Trash, Eject Disks and Lock Screen stay in the Tools module, where they ask first.
    private static let skipped: Set<QuickToggle> = [.emptyTrash, .ejectDisks, .lockScreen]

    var body: some View {
        let allowed = settings.shownToggles.filter { !Self.skipped.contains($0) }
        // The name is in the tile's header (spec HT-90).
        VStack(alignment: .leading, spacing: 4) {
            if onlyKeepAwake, size.columns > 1 {
                Text(keepAwakeState).font(.notch(size: 10)).foregroundStyle(.secondary).lineLimit(1)
            }
            if onlyKeepAwake {
                HStack { button(.keepAwake) }
            } else if size.rows > 1 {
                labelledGrid(allowed)
            } else {
                compactGrid(allowed)
            }
        }
    }

    /// One row tall: two rows of buttons right under the header (spec HT-91).
    private func compactGrid(_ allowed: [QuickToggle]) -> some View {
        let perRow = size.columns > 1 ? 5 : 2
        let shown = Array(allowed.prefix(perRow * 2))
        return Grid(horizontalSpacing: 4, verticalSpacing: 4) {
            ForEach(0..<max((shown.count + perRow - 1) / perRow, 1), id: \.self) { row in
                GridRow {
                    ForEach(0..<perRow, id: \.self) { column in
                        let index = row * perRow + column
                        if index < shown.count {
                            button(shown[index], side: 28).frame(maxWidth: .infinity)
                        } else {
                            Color.clear.frame(maxWidth: .infinity, maxHeight: 1)
                        }
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    /// Two or three rows tall: three named toggles a row, filling the tile from the top (spec HT-84).
    private func labelledGrid(_ allowed: [QuickToggle]) -> some View {
        let perRow = 3
        let rows = size.rows > 2 ? 5 : 3
        let shown = Array(allowed.prefix(perRow * rows))
        return Grid(horizontalSpacing: 4, verticalSpacing: 0) {
            ForEach(0..<max((shown.count + perRow - 1) / perRow, 1), id: \.self) { row in
                GridRow {
                    ForEach(0..<perRow, id: \.self) { column in
                        let index = row * perRow + column
                        if index < shown.count {
                            VStack(spacing: 3) {
                                button(shown[index])
                                Text(shown[index].shownTitle).font(.notch(size: 8)).foregroundStyle(.secondary)
                                    .lineLimit(1).minimumScaleFactor(0.8)
                            }
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                        } else {
                            Color.clear.frame(maxWidth: .infinity, maxHeight: .infinity)
                        }
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    private func button(_ toggle: QuickToggle, side: CGFloat = 30) -> some View {
        let isOn = toggles.isOn(toggle)
        return Button { _ = toggles.toggle(toggle) } label: {
            Image(systemName: toggle.symbol(isOn: isOn))
                .font(.system(size: 12, weight: .semibold))
                .frame(width: side, height: side)
                .background(Circle().fill(isOn ? Theme.blue : Theme.selectedFill))
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .foregroundStyle(.white)
        .accessibilityLabel(toggle.shownTitle)
    }

    private var keepAwakeState: String {
        guard toggles.isOn(.keepAwake) else { return "Off" }
        if let until = toggles.keepAwakeUntil { return "On until " + until.formatted(date: .omitted, time: .shortened) }
        return "On"
    }
}
