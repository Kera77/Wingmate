import SwiftUI

/// The Shortcuts module: search, folders and +, then the shortcuts as tiles to run with a click,
/// filling the module (spec AK-1…AK-12).
struct AppleShortcutsFeatureView: View {
    @Bindable var store: AppleShortcutsStore
    let isActive: Bool
    /// The panel closes when the Shortcuts app opens (spec AK-3, AK-8).
    let close: () -> Void

    @State private var search = ""
    @AppStorage("folded.shortcuts.recent") private var foldsRecent = false
    @AppStorage("folded.shortcuts.all") private var foldsAll = false
    @FocusState private var searchFocused: Bool

    /// The grid's width, for whole-point columns (spec D-54).
    @State private var gridWidth: CGFloat = 0

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            header
            if !store.folders.isEmpty, !store.showsHidden {
                CapsulePicker(items: [""] + store.folders, selection: $store.folder) { $0.isEmpty ? "All" : $0 }
            }
            content
                .tabContent(store.folder)
            if let output = store.output { outputStrip(output) }
        }
        .padding(.top, 4)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        // Read on opening and every minute while it shows (spec AK-1); typing goes to the search (spec AK-6).
        .task(id: isActive) {
            guard isActive else { return }
            searchFocused = true
            while !Task.isCancelled {
                await store.refresh()
                try? await Task.sleep(for: AppleShortcutsStore.refreshInterval)
            }
        }
    }

    // MARK: - Header

    private var header: some View {
        HStack(spacing: 8) {
            HStack(spacing: 5) {
                Image(systemName: "magnifyingglass").font(.notch(size: 11)).foregroundStyle(Color.white.level(0.5))
                TextField("Search shortcuts", text: $search)
                    .textFieldStyle(.plain)
                    .font(.notch(size: 12))
                    .focused($searchFocused)
                    .onSubmit { if let first = shown.first { store.run(first) } }
                    .onKeyPress(.escape) {
                        guard !search.isEmpty else { return .ignored }
                        search = ""
                        return .handled
                    }
            }
            .padding(.horizontal, 8)
            .frame(height: 24)
            .background(Capsule().fill(Color.white.level(0.1)))
            Spacer(minLength: 4)
            if !store.hidden.isEmpty {
                Button {
                    withAnimation(Motion.quick) { store.showsHidden.toggle() }
                } label: {
                    Image(systemName: store.showsHidden ? "eye.fill" : "eye.slash").font(.notch(size: 12, weight: .semibold))
                }
                .buttonStyle(.notch)
                .accessibilityLabel(store.showsHidden ? "Back to the shortcuts" : "Show hidden shortcuts")
            }
            Button(action: createNew) {
                Image(systemName: "plus").font(.notch(size: 13, weight: .semibold))
            }
            .buttonStyle(.notch)
            .accessibilityLabel("New shortcut")
        }
        .foregroundStyle(Color.white.level(0.85))
    }

    // MARK: - Grid

    private var shown: [AppleShortcut] { store.shown(search: search) }

    private var showsRecent: Bool {
        search.isEmpty && store.folder.isEmpty && !store.showsHidden && !store.recent().isEmpty
    }

    @ViewBuilder private var content: some View {
        if store.isLoaded, store.shortcuts.isEmpty {
            emptyState
        } else {
            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    if showsRecent {
                        section("Recent", store.recent(), isFolded: $foldsRecent)
                        section("All shortcuts", shown, isFolded: $foldsAll)
                    } else if shown.isEmpty, store.isLoaded {
                        Text(search.isEmpty ? "Nothing here" : "No shortcut matches “\(search)”")
                            .font(.notch(size: 12))
                            .foregroundStyle(Color.white.level(0.5))
                            .frame(maxWidth: .infinity, alignment: .center)
                            .padding(.top, 20)
                    } else {
                        grid(shown)
                    }
                }
                .padding(.bottom, 6)
                .frame(maxWidth: .infinity, alignment: .leading)
                .readWidth($gridWidth)
            }
            .scrollIndicators(.never)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private func section(_ title: String, _ shortcuts: [AppleShortcut], isFolded: Binding<Bool>) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            FoldingHeader(title: title, isFolded: isFolded)
            if !isFolded.wrappedValue { grid(shortcuts) }
        }
    }

    private func grid(_ shortcuts: [AppleShortcut]) -> some View {
        LazyVGrid(columns: SharpGrid.columns(minimum: 118, spacing: 8, in: gridWidth), spacing: 8) {
            ForEach(shortcuts) { shortcut in
                ShortcutTile(
                    shortcut: shortcut, state: store.states[shortcut.id], lastRun: store.lastRuns[shortcut.id],
                    isPinned: store.isPinned(shortcut)
                ) { store.run(shortcut) }
                .contextMenu { menu(for: shortcut) }
            }
        }
    }

    @ViewBuilder private func menu(for shortcut: AppleShortcut) -> some View {
        Button("Run") { store.run(shortcut) }
        Button("Edit in Shortcuts") {
            AppleShortcutsStore.edit(shortcut)
            close()
        }
        Divider()
        Button(store.isPinned(shortcut) ? "Unpin" : "Pin to top") { store.setPinned(shortcut, !store.isPinned(shortcut)) }
        Button(store.isHidden(shortcut) ? "Show" : "Hide") { store.setHidden(shortcut, !store.isHidden(shortcut)) }
        Divider()
        // One shortcut among the Tools: a new one takes the old one's place (spec AK-13).
        if store.isToolsShortcut(shortcut) {
            Button("Remove from Tools") { store.setToolsShortcut(nil) }
        } else {
            Button(store.toolsShortcut == nil ? "Add to Tools" : "Put in Tools instead of \(store.toolsShortcut?.name ?? "")") {
                store.setToolsShortcut(shortcut)
            }
        }
    }

    private var emptyState: some View {
        VStack(spacing: 8) {
            Image(systemName: "square.stack.3d.up").font(.notch(size: 26)).foregroundStyle(Color.white.level(0.4))
            Text("No shortcuts yet").font(.notch(size: 13, weight: .semibold))
            Button("New shortcut", action: createNew).buttonStyle(.notch)
        }
        .foregroundStyle(Color.white.level(0.8))
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: - Output

    private func outputStrip(_ output: ShortcutOutput) -> some View {
        HStack(alignment: .top, spacing: 8) {
            VStack(alignment: .leading, spacing: 2) {
                Text(output.name).font(.notch(size: 10, weight: .semibold)).foregroundStyle(Color.white.level(0.5))
                Text(output.text ?? "Output added to the Tray")
                    .font(.notch(size: 11))
                    .foregroundStyle(Color.white.level(0.85))
                    .lineLimit(3)
                    .textSelection(.enabled)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if let text = output.text {
                Button("Copy") {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(text, forType: .string)
                }
                .buttonStyle(.notch)
                .font(.notch(size: 11, weight: .semibold))
            }
            Button {
                withAnimation(Motion.quick) { store.output = nil }
            } label: {
                Image(systemName: "xmark.circle.fill").font(.notch(size: 13)).foregroundStyle(Color.white.level(0.55))
            }
            .buttonStyle(.notch)
            .accessibilityLabel("Close")
        }
        .padding(8)
        .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Color.white.level(0.08)))
    }

    private func createNew() {
        AppleShortcutsStore.createNew()
        close()
    }
}

/// One shortcut: its colour, name, last run and what its run is doing (spec AK-2, AK-12).
struct ShortcutTile: View {
    let shortcut: AppleShortcut
    let state: ShortcutRunState?
    let lastRun: Date?
    let isPinned: Bool
    let run: () -> Void

    private static let palette: [Color] = [.blue, .purple, .pink, .orange, .green, .teal, .indigo, .red, .mint, .cyan]

    /// The same name always gets the same colour.
    static func color(for name: String) -> Color {
        let hash = name.unicodeScalars.reduce(UInt32(5381)) { ($0 &* 33) &+ $1.value }
        return palette[Int(hash % UInt32(palette.count))]
    }

    var body: some View {
        Button(action: run) {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 4) {
                    stateMark
                    Spacer(minLength: 0)
                    if isPinned { Image(systemName: "pin.fill").font(.notch(size: 9)).foregroundStyle(Color.white.level(0.7)) }
                }
                .frame(height: 14)
                Text(shortcut.name)
                    .font(.notch(size: 12, weight: .semibold))
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Spacer(minLength: 0)
                if let lastRun {
                    TimelineView(.periodic(from: .now, by: 30)) { context in
                        Text(AppleShortcutsStore.ago(lastRun, now: context.date))
                            .font(.notch(size: 9))
                            .foregroundStyle(Color.white.level(0.7))
                    }
                }
            }
            .foregroundStyle(.white)
            .padding(8)
            .frame(maxWidth: .infinity, minHeight: 66, alignment: .topLeading)
            .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Self.color(for: shortcut.name).opacity(0.55)))
            .contentShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        }
        .buttonStyle(.notch)
        .notchHover(.rounded(10))
        .help(failure ?? "")
        .accessibilityLabel("Run \(shortcut.name)")
    }

    private var failure: String? {
        if case .failed(let reason) = state { return reason }
        return nil
    }

    @ViewBuilder private var stateMark: some View {
        switch state {
        case .running:
            ProgressView().controlSize(.mini).tint(.white)
        case .done:
            Image(systemName: "checkmark.circle.fill").font(.notch(size: 12)).foregroundStyle(Theme.green)
        case .failed:
            Image(systemName: "exclamationmark.circle.fill").font(.notch(size: 12)).foregroundStyle(.red)
        case nil:
            Image(systemName: "play.fill").font(.notch(size: 9)).foregroundStyle(Color.white.level(0.75))
        }
    }
}

/// The Home's Shortcuts tile: up to four pinned or last run shortcuts (spec AK-11), or the one
/// picked with a right-click, large; 1×1 shows one (spec AK-14).
struct ShortcutsTileContent: View {
    var store: AppleShortcutsStore
    /// Two rows tall: two rows of shortcuts (spec HT-58).
    var rows = 1
    var columns = 2

    private var shortcuts: [AppleShortcut] {
        if let one = store.tileShortcut { return [one] }
        if columns < 2 { return Array(store.favourites(limit: 1)) }
        return store.favourites(limit: rows > 1 ? 8 : 4)
    }

    var body: some View {
        let shortcuts = shortcuts
        Group {
            if shortcuts.isEmpty {
                TileEmptyView(title: "Shortcuts", text: store.isLoaded ? "Pin a shortcut" : "Loading…")
            } else if shortcuts.count == 1, let one = shortcuts.first {
                // One shortcut fills the tile (spec AK-14).
                button(one, large: true)
            } else {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: min(shortcuts.count, 4)), spacing: 6) {
                    ForEach(shortcuts) { button($0, large: false) }
                }
            }
        }
        // Read again when older than a minute: a shortcut made since shows (spec AK-15).
        .task { if !store.isLoaded || store.isStale { await store.refresh() } }
    }

    private func button(_ shortcut: AppleShortcut, large: Bool) -> some View {
        Button { store.run(shortcut) } label: {
            VStack(spacing: large ? 5 : 3) {
                Image(systemName: icon(for: shortcut)).font(.notch(size: large ? 20 : 13, weight: .semibold))
                Text(shortcut.name).font(.notch(size: large ? 11 : 9, weight: .medium)).lineLimit(2).multilineTextAlignment(.center)
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 4)
            .frame(maxWidth: .infinity, minHeight: 44, maxHeight: .infinity)
            .background(RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(ShortcutTile.color(for: shortcut.name).opacity(0.55)))
            .contentShape(Rectangle())
        }
        .buttonStyle(.notch)
        .notchHover(.rounded(8))
        .accessibilityLabel("Run \(shortcut.name)")
    }

    private func icon(for shortcut: AppleShortcut) -> String {
        switch store.states[shortcut.id] {
        case .running: "hourglass"
        case .done: "checkmark"
        case .failed: "exclamationmark.triangle.fill"
        case nil: "play.fill"
        }
    }
}

/// The Home Shortcuts tile's right-click menu: one shortcut, or the pinned and recent ones (spec AK-14).
struct ShortcutsTileMenu: View {
    var store: AppleShortcutsStore

    var body: some View {
        Menu("Show Shortcut") {
            Toggle("Pinned and Recent", isOn: Binding(
                get: { store.tileShortcut == nil },
                set: { if $0 { store.setTileShortcut(nil) } }
            ))
            Divider()
            ForEach(store.shortcuts.filter { !store.isHidden($0) }) { shortcut in
                Toggle(shortcut.name, isOn: Binding(
                    get: { store.tileShortcut?.id == shortcut.id },
                    set: { if $0 { store.setTileShortcut(shortcut) } }
                ))
            }
        }
    }
}
