import SwiftUI

/// The bar above the tiles while arranging: Add Tiles opens or closes the drawer, Done ends it (spec HT-64).
struct HomeArrangeBar: View {
    let arrange: HomeArrangeActions

    var body: some View {
        HStack(spacing: 8) {
            Text("Arrange Home")
                .font(.notch(size: 12, weight: .semibold))
            Text("Drag to move · corner to resize")
                .font(.notch(size: 10))
                .foregroundStyle(.secondary)
                .lineLimit(1)
            Spacer(minLength: 6)
            Button {
                withAnimation(Motion.spring) { arrange.setDrawer(!arrange.isDrawerOpen) }
            } label: {
                Label(arrange.isDrawerOpen ? "Hide Tiles" : "Add Tiles", systemImage: arrange.isDrawerOpen ? "chevron.down" : "plus")
                    .font(.notch(size: 11, weight: .semibold))
                    .padding(.horizontal, 9)
                    .frame(height: 22)
                    .background(Capsule().fill(Theme.selectedFill))
            }
            .buttonStyle(.plain)
            Button {
                withAnimation(Motion.spring) { arrange.stop() }
            } label: {
                Text("Done")
                    .font(.notch(size: 11, weight: .semibold))
                    .padding(.horizontal, 11)
                    .frame(height: 22)
                    .background(Capsule().fill(Theme.blue))
            }
            .buttonStyle(.plain)
            .keyboardShortcut(.defaultAction)
        }
        .foregroundStyle(.white)
        .padding(.bottom, 8)
    }
}

/// The Home's right-click menu (spec HT-60): only on the Home.
struct HomeMenuItems: View {
    let arrange: HomeArrangeActions

    var body: some View {
        Button("Add Tiles…") { withAnimation(Motion.spring) { arrange.start(true) } }
        if arrange.isArranging {
            Button("Done Arranging") { withAnimation(Motion.spring) { arrange.stop() } }
        } else {
            Button("Arrange Home") { withAnimation(Motion.spring) { arrange.start(false) } }
        }
    }
}

/// A tile's right-click menu: its own choices, its size, removing it, then the Home's (spec HT-60, HT-77).
struct HomeTileMenuItems: View {
    let tile: HomeTile
    var tiles: HomeTileSettings
    let services: HomeTileServices
    let arrange: HomeArrangeActions

    var body: some View {
        if tile == .trayFiles {
            TrayTileSourceMenu(tray: services.tray, settings: tiles)
        }
        if tile == .shortcuts {
            ShortcutsTileMenu(store: .shared)
        }
        if tile.sizes.count > 1 {
            Menu("Size") {
                ForEach(tile.sizes, id: \.self) { size in
                    Toggle(size.label, isOn: Binding(
                        get: { tiles.size(of: tile) == size },
                        set: { if $0 { withAnimation(Motion.spring) { tiles.resize(tile, to: size) } } }
                    ))
                }
            }
        }
        Button("Remove from Home") { withAnimation(Motion.spring) { tiles.remove(tile) } }
        Divider()
        HomeMenuItems(arrange: arrange)
    }
}

/// The small grey minus at a tile's top left while arranging (spec HT-66).
struct TileRemoveButton: View {
    let tile: HomeTile
    let remove: () -> Void

    var body: some View {
        Button(action: remove) {
            Image(systemName: "minus.circle.fill")
                .font(.system(size: 15))
                .symbolRenderingMode(.palette)
                .foregroundStyle(.white, Color(white: 0.35))
                .shadow(color: .black.opacity(0.4), radius: 2)
        }
        .buttonStyle(.plain)
        .offset(x: -5, y: -5)
        .accessibilityLabel("Remove \(tile.title)")
    }
}

/// The white arc at a tile's bottom right corner while arranging, as on the modules (spec HT-65, RS-1).
struct TileResizeHandle: View {
    @State private var isHovered = false

    var body: some View {
        CornerArc(radius: Theme.Radius.large, inset: 2)
            .stroke(Color.white.opacity(isHovered ? 1 : 0.75), style: StrokeStyle(lineWidth: 3.5, lineCap: .round))
            .frame(width: 26, height: 26)
            .contentShape(Rectangle())
            .onHover { isHovered = $0 }
            .accessibilityLabel("Resize")
    }
}

/// The drawer under the Home: a search field and every tile by module, to add by dragging, ⊕ or a
/// double click; each with its sizes to pick from (spec HT-61…HT-63).
struct HomeTileDrawer: View {
    var tiles: HomeTileSettings
    let services: HomeTileServices
    /// A grid cell's side, for the previews' scale.
    let cell: CGFloat
    /// A tile dragged out: where the pointer is in the Home, nil when it ends.
    let drag: (HomeTile, TileSize, CGPoint?) -> Void
    let drop: (HomeTile, TileSize) -> Void
    let flash: (HomeTile) -> Void
    /// The modules' order, as in the settings (spec HT-21).
    var order: [FeatureID] = FeatureID.allCases
    var close: () -> Void = {}

    @State private var search = ""
    @State private var chosen: [HomeTile: TileSize] = [:]
    @State private var closed: Set<FeatureID> = []
    @FocusState private var isSearchFocused: Bool
    @Environment(\.pinNotch) private var pinNotch

    var body: some View {
        let groups = HomeTileGroup.catalog(order: order).compactMap { group -> HomeTileGroup? in
            let found = group.tiles.filter { $0.matches(search) }
            return found.isEmpty ? nil : HomeTileGroup(feature: group.feature, tiles: found)
        }
        VStack(spacing: 8) {
            Divider().overlay(Color.white.opacity(0.12))
            searchField
            ScrollView(.vertical) {
                LazyVStack(alignment: .leading, spacing: 6) {
                    if groups.isEmpty {
                        Text("No tile matches “\(search)”").font(.notch(size: 11)).foregroundStyle(.secondary).padding(.top, 8)
                    }
                    ForEach(groups) { group in groupView(group) }
                }
                .padding(.bottom, 8)
            }
            .scrollIndicators(.never)
        }
        .onAppear {
            pinNotch()
            isSearchFocused = true
        }
    }

    private var searchField: some View {
        HStack(spacing: 6) {
            Image(systemName: "magnifyingglass").font(.system(size: 11)).foregroundStyle(.secondary)
            TextField("Search tiles", text: $search)
                .textFieldStyle(.plain)
                .font(.notch(size: 12))
                .focused($isSearchFocused)
                .onKeyPress(.escape) {
                    // Esc clears the search first, then closes the drawer (spec HT-63).
                    if search.isEmpty { close() } else { search = "" }
                    return .handled
                }
            if !search.isEmpty {
                Button { search = "" } label: { Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary) }
                    .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 9)
        .frame(height: 26)
        .background(RoundedRectangle(cornerRadius: Theme.Radius.medium, style: .continuous).fill(Theme.selectedFill))
    }

    @ViewBuilder
    private func groupView(_ group: HomeTileGroup) -> some View {
        // While searching every group is open.
        let isOpen = !closed.contains(group.feature) || !search.isEmpty
        Button {
            withAnimation(Motion.quick) {
                if closed.contains(group.feature) { closed.remove(group.feature) } else { closed.insert(group.feature) }
            }
        } label: {
            HStack(spacing: 6) {
                Image(symbol: group.feature.symbolName).font(.system(size: 11, weight: .semibold))
                Text(group.feature.title).font(.notch(size: 11, weight: .semibold))
                Spacer()
                Image(systemName: "chevron.down")
                    .font(.system(size: 9, weight: .semibold))
                    .rotationEffect(.degrees(isOpen ? 0 : -90))
            }
            .foregroundStyle(Color.white.level(0.8))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .padding(.top, 4)
        if isOpen {
            ForEach(group.tiles) { tile in row(tile) }
        }
    }

    private func row(_ tile: HomeTile) -> some View {
        let isAdded = tiles.contains(tile)
        let size = chosen[tile] ?? tiles.size(of: tile) ?? tile.size
        return HStack(spacing: 10) {
            preview(tile, size: size)
            VStack(alignment: .leading, spacing: 4) {
                Text(tile.title).font(.notch(size: 12, weight: .semibold))
                HStack(spacing: 4) {
                    ForEach(tile.sizes, id: \.self) { option in sizeChip(tile, option, isOn: option == size) }
                }
            }
            Spacer(minLength: 4)
            if isAdded {
                Image(systemName: "checkmark.circle.fill").font(.system(size: 16)).foregroundStyle(Theme.green)
                    .accessibilityLabel("On the Home")
            } else {
                Button { withAnimation(Motion.spring) { tiles.add(tile, size: size) } } label: {
                    Image(systemName: "plus.circle.fill").font(.system(size: 18)).foregroundStyle(Color.white.level(0.7))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Add \(tile.title)")
            }
        }
        .padding(6)
        .background(RoundedRectangle(cornerRadius: Theme.Radius.medium, style: .continuous).fill(Theme.fill))
        .contentShape(Rectangle())
        .onTapGesture(count: 2) { if !isAdded { withAnimation(Motion.spring) { tiles.add(tile, size: size) } } }
        .onTapGesture { if isAdded { flash(tile) } }
        .gesture(isAdded ? nil : addDrag(tile, size: size))
        .opacity(isAdded ? 0.6 : 1)
    }

    /// A live preview of the tile at the picked size, scaled down (spec HT-62).
    private func preview(_ tile: HomeTile, size: TileSize) -> some View {
        let side = max(cell, 60)
        let width = side * CGFloat(size.columns) + HomeLayout.gap * CGFloat(size.columns - 1)
        let height = side * CGFloat(size.rows) + HomeLayout.gap * CGFloat(size.rows - 1)
        let scale = min(110 / width, 64 / height)
        return HomeTileCard(tile: tile, viewportSpace: HomeFeatureView.space, isArranging: true, open: { _, _ in }, content: {
            HomeTileContent(tile: tile, services: services, size: size)
        })
        .frame(width: width, height: height)
        .scaleEffect(scale)
        .frame(width: width * scale, height: height * scale)
        .frame(width: 110, height: 64)
        .allowsHitTesting(false)
    }

    private func sizeChip(_ tile: HomeTile, _ size: TileSize, isOn: Bool) -> some View {
        Button {
            withAnimation(Motion.quick) { chosen[tile] = size }
            // On the Home already: the chip resizes it there (spec HT-62).
            if tiles.contains(tile) { withAnimation(Motion.spring) { tiles.resize(tile, to: size) } }
        } label: {
            Text(size.label)
                .font(.notch(size: 9.5, weight: .semibold))
                .monospacedDigit()
                .padding(.horizontal, 6)
                .frame(height: 17)
                .background(Capsule().fill(isOn ? Theme.blue : Theme.selectedFill))
        }
        .buttonStyle(.plain)
        .foregroundStyle(.white)
    }

    private func addDrag(_ tile: HomeTile, size: TileSize) -> some Gesture {
        DragGesture(minimumDistance: 6, coordinateSpace: .named(HomeFeatureView.arrangeSpace))
            .onChanged { value in drag(tile, size, value.location) }
            .onEnded { _ in drop(tile, size) }
    }
}
