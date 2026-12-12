import SwiftUI

/// What the tiles read and act on (spec HT-7): the services the notch already has.
@MainActor
struct HomeTileServices {
    let calendar: CalendarService
    let stats: StatsService
    let notifications: NotificationService
    let badges: BadgeService
    let reminders: RemindersStore
    let notes: NotesStore
    let calculator: CalculatorStore
    let usage: ClaudeUsageService
    let chat: ClaudeChatService
    let sessions: ClaudeSessionService
    let battery: BatteryService
    let clipboard: ClipboardStore
    let tray: TrayStore
    let music: MusicService
}

/// The grid as the notch shows it.
struct ShownGrid {
    let placements: [TilePlacement]
    let columns: Int
    let rows: Int
}

/// A tile dragged out of the drawer, at the size picked, and where the pointer is (spec HT-63).
struct IncomingTile {
    let tile: HomeTile
    let size: TileSize
    let location: CGPoint
}

/// What the notch does for the Home's arranging (spec HT-60…HT-68).
struct HomeArrangeActions {
    var isArranging = false
    var isDrawerOpen = false
    var drawerHeight: CGFloat = 0
    /// The modules' order, for the drawer's groups (spec HT-61).
    var order: [FeatureID] = FeatureID.allCases
    var start: @MainActor (Bool) -> Void = { _ in }
    var stop: @MainActor () -> Void = {}
    var setDrawer: @MainActor (Bool) -> Void = { _ in }
}

/// The Home: the chosen tiles in a grid that scrolls, or the clock when there are none (spec HT-1…HT-6, HT-39).
/// Right-click adds tiles from a drawer under it, or arranges them: move, resize, remove (spec HT-60…HT-68).
struct HomeFeatureView: View {
    var tiles: HomeTileSettings
    let services: HomeTileServices
    /// The Home is on screen: the tiles read their numbers only then (spec HT-9).
    let isActive: Bool
    var arrange = HomeArrangeActions()
    /// A tile (or a part of one) clicked, with where it is in the visible Home (spec HT-11, HT-27).
    let open: @MainActor @Sendable (HomeTile, FeatureID?, UnitPoint) -> Void

    static let space = "homeViewport"
    /// The whole Home with its drawer: a drawer tile is dragged across it (spec HT-63).
    static let arrangeSpace = "homeArrange"
    /// The grid's margin while arranging: room for the minus at each tile's corner (spec HT-82).
    static let arrangeInset: CGFloat = 7

    /// The tile being dragged to another place, and how far (spec HT-44).
    @State private var dragged: HomeTile?
    @State private var dragOffset = CGSize.zero
    /// The tile whose corner is dragged, and the size it would take (spec HT-65).
    @State private var resizing: (tile: HomeTile, size: TileSize)?
    /// How far the corner is dragged: the tile follows it smoothly (spec HT-81).
    @State private var resizeDrag = CGSize.zero
    /// A tile dragged out of the drawer: its size and where the pointer is (spec HT-63).
    @State private var incoming: IncomingTile?
    /// The grid's frame in the arrange space and its cell step, for a drawer drop.
    @State private var gridFrame = CGRect.zero
    @State private var gridStep: CGFloat = 1
    /// A tile already on the Home, flashed when picked in the drawer (spec HT-62).
    @State private var flashed: HomeTile?

    var body: some View {
        VStack(spacing: 0) {
            if arrange.isArranging { HomeArrangeBar(arrange: arrange) }
            if tiles.tiles.isEmpty, !arrange.isArranging {
                HomeClockView(showsHint: true)
            } else {
                GeometryReader { proxy in
                    // While arranging, a small margin keeps the corner minus whole (spec HT-82).
                    let inset: CGFloat = arrange.isArranging ? Self.arrangeInset : 0
                    ScrollView(.vertical) {
                        grid(width: proxy.size.width - 2 * inset)
                            .padding(inset)
                    }
                    .scrollIndicators(.never)
                    .coordinateSpace(.named(Self.space))
                    .environment(\.homeViewport, proxy.size)
                    .environment(\.openTilePart) { [open] tile, part in open(tile, part, .center) }
                }
            }
            if arrange.isDrawerOpen {
                HomeTileDrawer(
                    tiles: tiles, services: services, cell: gridStep - HomeLayout.gap,
                    drag: { tile, size, location in incoming = location.map { IncomingTile(tile: tile, size: size, location: $0) } },
                    drop: dropFromDrawer,
                    flash: flash,
                    order: arrange.order,
                    close: { withAnimation(Motion.spring) { arrange.setDrawer(false) } }
                )
                .frame(height: arrange.drawerHeight)
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .coordinateSpace(.named(Self.arrangeSpace))
        .overlay(alignment: .topLeading) { incomingGhost }
        .contentShape(Rectangle())
        .contextMenu { HomeMenuItems(arrange: arrange) }
        .onAppear { visibilityChanged(isActive) }
        .onChange(of: isActive) { _, active in visibilityChanged(active) }
        .onDisappear { visibilityChanged(false) }
    }

    /// The System's readings and the month page follow the Home being shown (spec HT-9, HT-18).
    private func visibilityChanged(_ visible: Bool) {
        let shown = Set(tiles.tiles.map(\.feature))
        services.stats.setTilesVisible(visible && shown.contains(.stats), processes: visible && tiles.contains(.topProcesses))
        guard visible else {
            ReminderTilePager.shared.reset()
            return MonthTilePager.shared.reset()
        }
        if shown.contains(.weather) || tiles.contains(.today) { WeatherService.shared.refreshIfStale() }
        if shown.contains(.claudeUsage) { services.usage.refreshIfStale() }
        if shown.contains(.music) { services.music.refresh() }
        if tiles.contains(.latestNote) || tiles.contains(.quickNote) { services.notes.refreshLatest() }
        if tiles.contains(.favoriteNotes) { Task { [notes = services.notes] in await notes.refreshFavorites() } }
    }

    /// What the grid shows: the saved grid itself while arranging, with a free row below (spec HT-64,
    /// HT-68); otherwise trimmed and centred (spec HT-39).
    private var layout: ShownGrid {
        if arrange.isArranging {
            let placed = HomeLayout.placements(tiles.slots)
            return ShownGrid(placements: placed, columns: HomeLayout.columns, rows: HomeLayout.rows(of: placed) + 1)
        }
        let shown = HomeLayout.shown(tiles.slots)
        return ShownGrid(placements: shown.placements, columns: shown.columns, rows: HomeLayout.rows(of: shown.placements))
    }

    /// The tiles where they were put, the widest row filling the width (spec HT-38, HT-39).
    private func grid(width: CGFloat) -> some View {
        let layout = layout
        let cell = HomeLayout.cell(width: width, columns: layout.columns)
        let step = cell + HomeLayout.gap
        return ZStack(alignment: .topLeading) {
            if arrange.isArranging { emptyCells(rows: layout.rows, columns: layout.columns, step: step) }
            if let target = dropTarget(placements: layout.placements, step: step) ?? incomingTarget(step: step)
                ?? resizeTarget(placements: layout.placements) {
                // Where the dragged tile would land (spec HT-44, HT-63).
                RoundedRectangle(cornerRadius: Theme.Radius.large, style: .continuous)
                    .strokeBorder(Color.white.level(0.35), style: StrokeStyle(lineWidth: 1.5, dash: [5, 4]))
                    .frame(width: span(target.size.columns, step), height: span(target.size.rows, step))
                    .offset(x: step * CGFloat(target.column), y: step * CGFloat(target.row))
            }
            ForEach(layout.placements, id: \.tile) { placement in
                tileView(placement, step: step)
            }
        }
        .frame(width: width, height: max(step * CGFloat(layout.rows) - HomeLayout.gap, 0), alignment: .topLeading)
        .animation(Motion.spring, value: layout.placements)
        .onGeometryChange(for: CGRect.self) { $0.frame(in: .named(Self.arrangeSpace)) } action: { gridFrame = $0 }
        .onChange(of: step, initial: true) { _, new in gridStep = new }
    }

    private func span(_ count: Int, _ step: CGFloat) -> CGFloat { step * CGFloat(count) - HomeLayout.gap }

    private func tileView(_ placement: TilePlacement, step: CGFloat) -> some View {
        let isDragged = dragged == placement.tile
        let resized = resizing?.tile == placement.tile ? resizing?.size : nil
        let size = resized ?? placement.size
        let frame = resized == nil ? CGSize(width: span(size.columns, step), height: span(size.rows, step))
            : liveSize(placement, step: step)
        return HomeTileCard(
            tile: placement.tile, viewportSpace: Self.space, isArranging: arrange.isArranging,
            isFlashed: flashed == placement.tile, open: { open($0, nil, $1) },
            content: { HomeTileContent(tile: placement.tile, services: services, size: size) }
        )
        .frame(width: frame.width, height: frame.height)
        .overlay(alignment: .topLeading) {
            if arrange.isArranging {
                TileRemoveButton(tile: placement.tile) { withAnimation(Motion.spring) { tiles.remove(placement.tile) } }
            }
        }
        .overlay(alignment: .bottomTrailing) {
            if arrange.isArranging, placement.tile.sizes.count > 1 {
                TileResizeHandle()
                    .gesture(resizeGesture(placement, step: step))
            }
        }
        .contextMenu { HomeTileMenuItems(tile: placement.tile, tiles: tiles, services: services, arrange: arrange) }
        .offset(x: step * CGFloat(placement.column), y: step * CGFloat(placement.row))
        .offset(isDragged ? dragOffset : .zero)
        .scaleEffect(isDragged ? 1.03 : 1)
        .shadow(color: .black.opacity(isDragged || resized != nil ? 0.35 : 0), radius: 8, y: 3)
        .zIndex(isDragged || resized != nil ? 1 : 0)
        .gesture(moveGesture(placement, step: step))
    }

    /// The free cells while arranging: places to drop into (spec HT-64).
    private func emptyCells(rows: Int, columns: Int, step: CGFloat) -> some View {
        ForEach(0..<(rows * columns), id: \.self) { index in
            RoundedRectangle(cornerRadius: Theme.Radius.large, style: .continuous)
                .fill(Color.white.opacity(0.04))
                .frame(width: step - HomeLayout.gap, height: step - HomeLayout.gap)
                .offset(x: step * CGFloat(index % columns), y: step * CGFloat(index / columns))
        }
    }

    private func flash(_ tile: HomeTile) {
        withAnimation(Motion.quick) { flashed = tile }
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(900))
            withAnimation(Motion.quick) { if flashed == tile { flashed = nil } }
        }
    }
}

// MARK: - Moving a tile in the notch (spec HT-44)

extension HomeFeatureView {
    private func moveGesture(_ placement: TilePlacement, step: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 6)
            .onChanged { value in
                if dragged != placement.tile { dragged = placement.tile }
                dragOffset = value.translation
            }
            .onEnded { value in
                let spot = landing(placement, translation: value.translation, step: step)
                withAnimation(Motion.spring) {
                    tiles.put(placement.tile, row: spot.row, column: spot.column)
                    dragged = nil
                    dragOffset = .zero
                }
                DiagnosticsLog.append("home", "moved tile \(placement.tile.rawValue) to \(spot.row),\(spot.column)")
            }
    }

    /// Where a dragged tile lands in the saved grid: while arranging the grid is shown as saved.
    private func landing(_ placement: TilePlacement, translation: CGSize, step: CGFloat) -> GridCell {
        let cell = shownCell(placement, translation: translation, step: step)
        guard !arrange.isArranging else {
            let width = min(placement.size.columns, HomeLayout.columns)
            return GridCell(row: max(cell.row, 0), column: min(max(cell.column, 0), HomeLayout.columns - width))
        }
        return HomeLayout.dropCell(of: placement.tile, shownRow: cell.row, shownColumn: cell.column, in: tiles.slots)
    }

    /// The shown cell under the dragged tile's top left corner.
    private func shownCell(_ placement: TilePlacement, translation: CGSize, step: CGFloat) -> GridCell {
        let column = Int((CGFloat(placement.column) + translation.width / max(step, 1)).rounded())
        let row = Int((CGFloat(placement.row) + translation.height / max(step, 1)).rounded())
        return GridCell(row: row, column: column)
    }

    /// The dragged tile's landing place, in the shown grid.
    private func dropTarget(placements: [TilePlacement], step: CGFloat) -> TilePlacement? {
        guard let dragged, let placement = placements.first(where: { $0.tile == dragged }) else { return nil }
        let spot = landing(placement, translation: dragOffset, step: step)
        guard !arrange.isArranging else {
            return TilePlacement(tile: dragged, row: spot.row, column: spot.column, size: placement.size)
        }
        guard let origin = HomeLayout.shownOrigin(HomeLayout.placements(tiles.slots)) else { return nil }
        return TilePlacement(tile: dragged, row: spot.row - origin.top, column: spot.column + origin.shift, size: placement.size)
    }

    /// The corner drag: the tile follows the pointer smoothly, between its smallest and largest
    /// size; a dashed frame shows the nearest allowed size, which it springs to on release
    /// (spec HT-65, HT-81).
    private func resizeGesture(_ placement: TilePlacement, step: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 2, coordinateSpace: .named(Self.arrangeSpace))
            .onChanged { value in
                let rows = (CGFloat(placement.size.rows) * step + value.translation.height) / max(step, 1)
                let columns = (CGFloat(placement.size.columns) * step + value.translation.width) / max(step, 1)
                let size = placement.tile.nearestSize(rows: Double(rows), columns: Double(columns))
                var transaction = Transaction()
                transaction.disablesAnimations = true
                withTransaction(transaction) {
                    resizeDrag = value.translation
                    if resizing?.size != size || resizing?.tile != placement.tile { resizing = (placement.tile, size) }
                }
            }
            .onEnded { _ in
                guard let resizing else { return }
                withAnimation(Motion.spring) {
                    tiles.resize(resizing.tile, to: resizing.size)
                    self.resizing = nil
                    resizeDrag = .zero
                }
            }
    }

    /// The resized tile's size under the pointer, kept within its smallest and largest size.
    private func liveSize(_ placement: TilePlacement, step: CGFloat) -> CGSize {
        let sizes = placement.tile.sizes
        let rows = (sizes.map(\.rows).min() ?? 1, sizes.map(\.rows).max() ?? 1)
        let columns = (sizes.map(\.columns).min() ?? 1, sizes.map(\.columns).max() ?? 1)
        let width = span(placement.size.columns, step) + resizeDrag.width
        let height = span(placement.size.rows, step) + resizeDrag.height
        return CGSize(
            width: min(max(width, span(columns.0, step)), span(columns.1, step)),
            height: min(max(height, span(rows.0, step)), span(rows.1, step))
        )
    }

    /// The size the resized tile takes on release, as a dashed frame (spec HT-81).
    private func resizeTarget(placements: [TilePlacement]) -> TilePlacement? {
        guard let resizing, let placement = placements.first(where: { $0.tile == resizing.tile }) else { return nil }
        return TilePlacement(tile: resizing.tile, row: placement.row, column: placement.column, size: resizing.size)
    }
}

// MARK: - Dropping a tile from the drawer (spec HT-63)

extension HomeFeatureView {
    /// The cell under a tile dragged from the drawer, in the grid as saved.
    private func incomingCell() -> GridCell? {
        guard let incoming, gridFrame.insetBy(dx: -8, dy: -8).contains(incoming.location) else { return nil }
        let column = Int(((incoming.location.x - gridFrame.minX) / max(gridStep, 1)).rounded(.down))
        let row = Int(((incoming.location.y - gridFrame.minY) / max(gridStep, 1)).rounded(.down))
        let width = min(incoming.size.columns, HomeLayout.columns)
        return GridCell(row: max(row, 0), column: min(max(column, 0), HomeLayout.columns - width))
    }

    private func incomingTarget(step: CGFloat) -> TilePlacement? {
        guard let incoming, let cell = incomingCell() else { return nil }
        return TilePlacement(tile: incoming.tile, row: cell.row, column: cell.column, size: incoming.size)
    }

    private func dropFromDrawer(_ tile: HomeTile, _ size: TileSize) {
        defer { incoming = nil }
        guard let cell = incomingCell() else { return }
        withAnimation(Motion.spring) { tiles.put(tile, row: cell.row, column: cell.column, size: size) }
        DiagnosticsLog.append("home", "added tile \(tile.rawValue) \(size.label) at \(cell.row),\(cell.column)")
    }

    /// The tile under the pointer while dragged out of the drawer.
    @ViewBuilder private var incomingGhost: some View {
        if let incoming {
            RoundedRectangle(cornerRadius: Theme.Radius.large, style: .continuous)
                .fill(Theme.selectedFill)
                .overlay(
                    HStack(spacing: 5) {
                        Image(symbol: incoming.tile.feature.symbolName)
                        Text(incoming.tile.title)
                    }
                    .font(.notch(size: 11, weight: .semibold))
                    .foregroundStyle(.white)
                )
                .frame(width: 120, height: 44)
                .position(incoming.location)
                .opacity(0.9)
                .allowsHitTesting(false)
        }
    }
}

private struct HomeViewportKey: EnvironmentKey {
    static let defaultValue = CGSize(width: 1, height: 1)
}

private struct OpenTilePartKey: EnvironmentKey {
    static let defaultValue: @MainActor @Sendable (HomeTile, FeatureID) -> Void = { _, _ in }
}

extension EnvironmentValues {
    /// The visible Home's size, for where a clicked tile is (spec HT-11).
    var homeViewport: CGSize {
        get { self[HomeViewportKey.self] }
        set { self[HomeViewportKey.self] = newValue }
    }

    /// Opens another module from a part of a tile (the Today tile, spec HT-27).
    var openTilePart: @MainActor @Sendable (HomeTile, FeatureID) -> Void {
        get { self[OpenTilePartKey.self] }
        set { self[OpenTilePartKey.self] = newValue }
    }
}
