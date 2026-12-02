import SwiftUI

/// A tile's card: the module's icon, the content, a hover highlight; a click opens the module (spec HT-6, HT-11).
struct HomeTileCard<Content: View>: View {
    let tile: HomeTile
    let viewportSpace: String
    /// Arranging: no click opens, the tile's buttons rest, a dashed edge (spec HT-64).
    var isArranging = false
    /// Picked in the drawer while already on the Home (spec HT-62).
    var isFlashed = false
    let open: (HomeTile, UnitPoint) -> Void
    @ViewBuilder let content: Content

    @Environment(\.homeViewport) private var viewport
    @State private var isHovered = false

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            // The module's icon and the tile's name; the content does not repeat it (spec HT-90).
            HStack(spacing: 4) {
                Image(symbol: tile.feature.symbolName)
                    .font(.system(size: 10, weight: .semibold))
                Text(tile.title)
                    .font(.notch(size: 10, weight: .semibold))
                    .lineLimit(1)
            }
            .foregroundStyle(.secondary)
            content
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
                .allowsHitTesting(!isArranging)
                .environment(\.tileTitle, tile.title)
        }
        .foregroundStyle(.white)
        .padding(10)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(
            RoundedRectangle(cornerRadius: Theme.Radius.large, style: .continuous)
                .fill(isHovered || isFlashed ? Theme.selectedFill : Theme.fill)
        )
        // What a swipe pages slides only inside the tile (spec HT-94).
        .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.large, style: .continuous))
        .overlay {
            if isArranging || isFlashed {
                RoundedRectangle(cornerRadius: Theme.Radius.large, style: .continuous)
                    .strokeBorder(
                        Color.white.opacity(isFlashed ? 0.8 : 0.28),
                        style: StrokeStyle(lineWidth: isFlashed ? 2 : 1, dash: isFlashed ? [] : [4, 3])
                    )
            }
        }
        .contentShape(RoundedRectangle(cornerRadius: Theme.Radius.large, style: .continuous))
        .onContinuousHover(coordinateSpace: .named(viewportSpace)) { phase in hoverChanged(phase) }
        .modifier(TileTap(isOn: !isArranging && !HomeTile.withFields.contains(tile), space: viewportSpace) { location in
            let anchor = UnitPoint(x: location.x / max(viewport.width, 1), y: location.y / max(viewport.height, 1))
            open(tile, anchor)
        })
        .accessibilityElement(children: .contain)
        .accessibilityLabel(tile.title)
        .accessibilityAction { open(tile, .center) }
    }

    /// The highlight, and the tile a pinch out would open (spec N-28).
    private func hoverChanged(_ phase: HoverPhase) {
        switch phase {
        case .active(let location):
            if !isHovered { withAnimation(Motion.hover) { isHovered = true } }
            let anchor = UnitPoint(x: location.x / max(viewport.width, 1), y: location.y / max(viewport.height, 1))
            HomeTileHover.current = (tile, anchor)
        case .ended:
            withAnimation(Motion.hover) { isHovered = false }
            if HomeTileHover.current?.tile == tile { HomeTileHover.current = nil }
        }
    }
}

/// The click that opens the module; left off on tiles with a text field, so a click there types (spec HT-28).
private struct TileTap: ViewModifier {
    let isOn: Bool
    let space: String
    let action: (CGPoint) -> Void

    func body(content: Content) -> some View {
        if isOn {
            content.onTapGesture(coordinateSpace: .named(space), perform: action)
        } else {
            content
        }
    }
}

/// A tile's title, its large value and a line under it.
struct TileValueView: View {
    let title: String
    let value: String
    var detail: String?
    var color: Color = .white

    @Environment(\.tileTitle) private var tileTitle

    /// The tile's name stands in its header: not repeated here (spec HT-90).
    private var showsTitle: Bool {
        !title.isEmpty && title.caseInsensitiveCompare(tileTitle) != .orderedSame
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 1) {
            if showsTitle {
                Text(title)
                    .font(.notch(size: 10, weight: .medium))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            Text(value)
                .font(.notch(size: 22, weight: .semibold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(color)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
            if let detail {
                Text(detail)
                    .font(.notch(size: 10))
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }
        }
    }
}

/// A small round button on a tile (spec HT-7): acts, does not open the module.
struct TileButton: View {
    let symbol: String
    let help: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 10, weight: .semibold))
                .frame(width: 22, height: 22)
                .background(Circle().fill(Theme.selectedFill))
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .foregroundStyle(.white)
        .accessibilityLabel(help)
    }
}

/// A line of a list on a tile: a leading mark, the text, a trailing note.
struct TileRow<Mark: View>: View {
    let text: String
    var note: String?
    @ViewBuilder let mark: Mark

    var body: some View {
        HStack(spacing: 5) {
            mark
            Text(text)
                .font(.notch(size: 11))
                .lineLimit(1)
            Spacer(minLength: 2)
            if let note {
                Text(note)
                    .font(.notch(size: 10))
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        }
    }
}

/// A task on a tile with its circle: a click ticks it, the row is struck through, then it is
/// completed and fades from the list, as in the task list beside the notch (spec HT-86, R-33).
struct TileCheckRow: View {
    let text: String
    var note: String?
    var color: Color = Theme.blue
    var isOverdue = false
    let complete: () -> Void

    @State private var isChecked = false

    var body: some View {
        HStack(spacing: 5) {
            Button(action: tick) {
                Image(systemName: isChecked ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 11))
                    .foregroundStyle(color)
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .disabled(isChecked)
            .help("Complete")
            .accessibilityLabel("Complete \(text)")
            Text(text)
                .font(.notch(size: 11))
                .strikethrough(isChecked)
                .foregroundStyle(isChecked ? Color.white.level(0.4) : isOverdue ? Theme.red : .white)
                .lineLimit(1)
            Spacer(minLength: 2)
            if let note {
                Text(note)
                    .font(.notch(size: 10))
                    .monospacedDigit()
                    .foregroundStyle(isOverdue && !isChecked ? Theme.red : .secondary)
                    .lineLimit(1)
            }
        }
    }

    private func tick() {
        withAnimation(Motion.quick) { isChecked = true }
        Task { @MainActor in
            // The tick shows a moment before the row goes.
            try? await Task.sleep(for: .milliseconds(450))
            withAnimation(.smooth(duration: 0.3)) { complete() }
        }
    }
}

extension EnvironmentValues {
    /// The name in the tile's header, so the content does not repeat it (spec HT-90).
    @Entry var tileTitle: String = ""
}

/// A tile's empty or not-allowed state (spec HT-8).
struct TileEmptyView: View {
    let title: String
    let text: String

    var body: some View {
        // The name is in the tile's header (spec HT-90).
        TileValueView(title: "", value: "—", detail: text)
    }
}

/// How many list lines fit a tile of this size.
extension TileSize {
    var lines: Int { rows == 1 ? (columns == 1 ? 2 : 3) : rows * 4 - 1 }
}

/// What a tile shows (spec HT-14), by module.
struct HomeTileContent: View {
    let tile: HomeTile
    let services: HomeTileServices
    let size: TileSize

    var body: some View {
        switch tile.feature {
        case .home, .calendar:
            CalendarTileContent(tile: tile, services: services, size: size)
        case .weather:
            WeatherTileContent(tile: tile, size: size)
        case .notifications, .reminders:
            InboxTileContent(tile: tile, services: services, size: size)
        case .notes, .calculator, .clipboard:
            TextTileContent(tile: tile, services: services, size: size)
        case .claudeUsage, .claudeChat, .claudeSessions, .battery:
            AITileContent(tile: tile, services: services, size: size)
        case .tray, .music:
            MediaTileContent(tile: tile, services: services, size: size)
        case .stats:
            StatsTileContent(tile: tile, stats: services.stats, size: size)
        default:
            ToolTileContent(tile: tile, size: size)
        }
    }
}

/// The clock and date: the Home without tiles (spec HT-1).
struct HomeClockView: View {
    var showsHint = false

    var body: some View {
        TimelineView(.everyMinute) { context in
            VStack(spacing: 4) {
                Text(context.date, format: .dateTime.hour().minute())
                    .font(.notch(size: 46, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                Text(context.date, format: .dateTime.weekday(.wide).month(.wide).day())
                    .font(.notch(size: 14, weight: .medium))
                    .foregroundStyle(.secondary)
                if showsHint {
                    Text("Right-click › Add Tiles")
                        .font(.notch(size: 11))
                        .foregroundStyle(.tertiary)
                        .padding(.top, 6)
                }
            }
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
}
