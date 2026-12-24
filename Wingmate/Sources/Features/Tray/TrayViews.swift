import AppKit
import SwiftUI
import UniformTypeIdentifiers

/// The file tray module (spec FT-1…FT-5): the tray and the attached folders as chips, their
/// files below. Files can be dragged out into any app and dropped in.
struct TrayFeatureView: View {
    @Bindable var store: TrayStore
    /// Opens a screenshot in the editor (spec SH-11).
    var edit: (URL) -> Void = { _ in }
    /// Sends files with AirDrop, from the side strip while a file is dragged (spec FT-29).
    var airDrop: ([URL]) -> Void = { _ in }
    /// Opens the large browser (spec FT-36).
    var expand: () -> Void = {}

    /// The file Space shows in Quick Look (spec FT-8).
    @State private var chosen: URL?
    @State private var enlarged: URL?
    @FocusState private var isFocused: Bool

    /// The folder dots; new colours go at the end so stored indices keep their colour (spec FT-4b).
    static let dotColours: [(name: String, colour: NSColor)] = [
        ("Red", .systemRed), ("Green", .systemGreen), ("Blue", .systemBlue), ("Orange", .systemOrange),
        ("Purple", .systemPurple), ("Pink", .systemPink), ("Yellow", .systemYellow), ("Teal", .systemTeal),
        ("Grey", .systemGray)
    ]

    static func dotColour(_ index: Int) -> Color {
        Color(nsColor: dotColours[index % dotColours.count].colour)
    }

    /// A coloured dot for the menu, not tinted like a template image.
    static func dotImage(_ colour: NSColor) -> NSImage {
        let image = NSImage(size: NSSize(width: 12, height: 12), flipped: false) { rect in
            colour.setFill()
            NSBezierPath(ovalIn: rect.insetBy(dx: 1, dy: 1)).fill()
            return true
        }
        image.isTemplate = false
        return image
    }

    /// The grid's width, for its columns.
    @State private var gridWidth: CGFloat = 0
    /// The renamed file's icon flies between its tile and the card (spec FT-30).
    @Namespace private var renameSpace

    private var selected: TrayFolder? {
        store.folders.first { $0.id == store.selectedFolder }
    }

    private var isScreenshots: Bool { store.selectedFolder == TrayStore.screenshotsID }

    /// Read in the background by the store, not on every redraw (spec FT-16).
    private var files: [URL] { store.shownFiles }

    var body: some View {
        TrayDragFrame(store: store, isLarge: false, airDrop: airDrop) { module }
    }

    private var module: some View {
        VStack(alignment: .leading, spacing: 10) {
            // Only a swipe over the tabs steps between them; elsewhere it switches modules (spec FT-4d).
            chips
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
                .onHover { store.isOverTabs = $0 }
            grid
                // Renaming: the file in the middle, the others blurred behind it (spec FT-30).
                .blur(radius: store.fileActions.renamingURL == nil ? 0 : 8)
                .allowsHitTesting(store.fileActions.renamingURL == nil)
                .overlay {
                    if let url = store.fileActions.renamingURL {
                        TrayRenameCard(actions: store.fileActions, url: url, space: renameSpace)
                    }
                }
            if !store.selection.isEmpty { TraySelectionBar(store: store) }
            if store.fileActions.showsBar {
                TrayFileActionsBar(actions: store.fileActions)
            }
        }
        .animation(.smooth(duration: 0.2), value: store.fileActions.state == .idle)
        .animation(Motion.spring, value: store.fileActions.renamingURL)
        .animation(Motion.quick, value: store.selection.isEmpty)
        .onChange(of: files, initial: true) { store.selection.show(files, isTray: store.shownTab == nil) }
        .onChange(of: store.shownTab) { store.selection.show(files, isTray: store.shownTab == nil) }
        .onChange(of: store.selectedFolder) { store.selection.clear() }
        .onDisappear { store.selection.clear() }
        .padding(.horizontal, 16)
        .padding(.top, 6)
        .padding(.bottom, 10)
        // Files deleted or added outside Wingmate since the last look (spec FT-16).
        .onAppear { store.refreshShownFiles() }
    }

    private var chips: some View {
        HStack(spacing: 8) {
            chip(title: "Tray", colour: Self.dotColour(store.colour(ofFixed: "tray")), isOn: store.selectedFolder == nil) {
                store.selectedFolder = nil
            }
            .contextMenu { colourMenu(current: store.colour(ofFixed: "tray")) { store.setColour($0, ofFixed: "tray") } }
            if store.showsScreenshots {
                chip(title: "Screenshots", colour: Self.dotColour(store.colour(ofFixed: "screenshots")), isOn: isScreenshots) {
                    store.selectedFolder = TrayStore.screenshotsID
                }
                .contextMenu {
                    colourMenu(current: store.colour(ofFixed: "screenshots")) { store.setColour($0, ofFixed: "screenshots") }
                }
            }
            ForEach(store.folders) { folder in
                chip(title: folder.name, colour: Self.dotColour(folder.colour), isOn: store.selectedFolder == folder.id) {
                    store.selectedFolder = folder.id
                }
                .contextMenu {
                    colourMenu(current: folder.colour) { store.setColour($0, of: folder) }
                    Button("Show in Finder") { store.url(of: folder).map { NSWorkspace.shared.activateFileViewerSelecting([$0]) } }
                    Button("Detach") { store.detach(folder) }
                }
                .dropDestination(for: URL.self) { urls, _ in
                    store.put(urls, into: folder, move: NSEvent.modifierFlags.contains(.option))
                    return true
                }
            }
            Button {
                store.attachFolder()
            } label: {
                HStack(spacing: 4) {
                    Circle().fill(Color.white.level(0.35)).frame(width: 7, height: 7)
                    Image(systemName: "plus").font(.notch(size: 10, weight: .bold))
                }
                .foregroundStyle(.white)
                .padding(.horizontal, 10)
                .frame(height: 24)
                .background(Capsule().fill(Color.white.level(0.1)))
            }
            .buttonStyle(.notch)
            .notchHover(.capsule)
            .help("Attach a folder")
            .accessibilityLabel("Attach a folder")
            Spacer(minLength: 0)
            // Tiles or a list (spec FT-11).
            CapsulePicker(items: [false, true], selection: $store.showsList) { $0 ? "List" : "Tiles" }
            CalendarIconButton(symbol: "arrow.up.left.and.arrow.down.right", help: "Browse folders", action: expand)
        }
    }

    /// The dot colour of a tab, from its right-click menu (spec FT-4b, FT-4c).
    private func colourMenu(current: Int, set: @escaping (Int) -> Void) -> some View {
        Menu("Colour") {
            ForEach(Self.dotColours.indices, id: \.self) { index in
                Button {
                    set(index)
                } label: {
                    let isOn = current % Self.dotColours.count == index
                    Label {
                        Text(isOn ? "\(Self.dotColours[index].name) ✓" : Self.dotColours[index].name)
                    } icon: {
                        Image(nsImage: Self.dotImage(Self.dotColours[index].colour))
                    }
                }
            }
        }
    }

    private func cell(_ url: URL, nameWidth: CGFloat = 90) -> some View {
        let trayItem = selected == nil ? store.trayItemByURL[url] : nil
        // Out of the tray a file moves; out of an attached folder it is copied (spec FT-12b).
        return TrayFileCell(
            url: url, isChosen: chosen == url, isEnlarged: enlarged == url, nameWidth: nameWidth,
            selection: store.selection, isRow: store.showsList, move: trayItem != nil, actions: store.fileActions, renameSpace: renameSpace,
            moved: { if let trayItem { store.remove(trayItem) } },
            // A double click opens a shot in the editor (spec SH-11).
            // A folder or a zip opens in the large view, never a Finder window (spec FT-44…FT-46).
            open: isScreenshots && ScreenshotFiles.isEditable(url) ? { edit(url) } : opener(url, inTray: trayItem != nil),
            choose: {
                chosen = url
                withAnimation(Motion.quick) { enlarged = enlarged == url ? nil : url }
                isFocused = true
            },
            // The file under the mouse is the one Space shows, no click needed (spec FT-8c).
            hovered: {
                chosen = url
                isFocused = true
                TrayQuickLook.shared.follow(url)
            }
        )
        .contextMenu {
            if store.selection.urls.count > 1, store.selection.urls.contains(url) {
                Button(store.selection.deleteTitle) { store.deleteSelected() }
            } else {
                Self.fileMenu(url, store: store, edit: isScreenshots && ScreenshotFiles.isEditable(url) ? edit : nil,
                              open: opener(url, inTray: trayItem != nil))
                Divider()
                if let trayItem {
                    Button("Remove from Tray") { store.remove(trayItem) }
                } else {
                    Button("Move to Trash") { store.moveToTrash([url]) }
                }
            }
        }
    }

    private func chip(title: String, colour: Color, isOn: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Circle().fill(colour).frame(width: 7, height: 7)
                Text(title)
                    .font(.notch(size: 11, weight: .semibold))
                    .lineLimit(1)
            }
            .foregroundStyle(isOn ? Color.black : Color.white)
            .padding(.horizontal, 10)
            .frame(height: 24)
            .background(Capsule().fill(isOn ? Color.white : Color.white.level(0.1)))
        }
        .buttonStyle(.notch)
        .notchHover(.capsule)
    }

    /// What the grid shows: the folder and the layout; either changing slides the files in.
    private var pageKey: [AnyHashable] { [AnyHashable(store.selectedFolder), AnyHashable(store.showsList)] }

    private var grid: some View {
        ScrollView(.vertical) {
            Group {
                if store.showsList {
                    LazyVStack(alignment: .leading, spacing: 2) {
                        ForEach(files, id: \.self) { cell($0) }
                    }
                } else {
                    let tiles = TrayTiles(in: gridWidth, files: files, wide: enlarged)
                    LazyVGrid(columns: tiles.columns, spacing: 10) {
                        ForEach(Array(files.enumerated()), id: \.element) { index, url in
                            cell(url, nameWidth: tiles.nameWidth(at: index)).trayTile(tiles, at: index)
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading).readWidth($gridWidth)
            // Switching between the tray and the folders, and Tiles | List, slides like the
            // notification tabs (spec FT-10, D-29).
            .id(pageKey)
            .transition(Motion.tab)
        }
        .animation(Motion.quick, value: pageKey)
        .scrollIndicators(.never)
        .focusable()
        .focusEffectDisabled()
        .focused($isFocused)
        .onKeyPress(.space) {
            guard let chosen else { return .ignored }
            TrayQuickLook.shared.toggle(chosen)
            return .handled
        }
        .onDisappear { TrayQuickLook.shared.close() }
        .overlay {
            if files.isEmpty {
                EmptyStateView(
                    symbol: isScreenshots ? "camera.viewfinder" : selected == nil ? "tray" : "folder",
                    text: isScreenshots ? "Press ⌃⇧S to take a screenshot."
                        : selected == nil ? "Drop files on the notch to keep them here." : "This folder is empty."
                )
            }
        }
        .dropDestination(for: URL.self) { urls, _ in
            if let selected {
                store.put(urls, into: selected, move: NSEvent.modifierFlags.contains(.option))
            } else {
                store.add(urls)
            }
            return true
        }
    }
}

extension TrayFeatureView {
    /// A folder or a zip shown in the large view, not the Finder (spec FT-44…FT-46).
    fileprivate func opener(_ url: URL, inTray: Bool) -> (() -> Void)? {
        TrayUnzip.opener(for: url, store: store, inTray: inTray) { folder in
            expand()
            TrayBrowser.shared.go(to: folder)
        }
    }
}

extension TrayFeatureView {
    /// A file's right-click menu, in the small view and the browser (spec FT-5, FT-24…FT-27, FT-41).
    /// A folder's or a zip's Open stays in the Tray (spec FT-44).
    @ViewBuilder
    static func fileMenu(_ url: URL, store: TrayStore, edit: ((URL) -> Void)?, open: (() -> Void)? = nil) -> some View {
        if let edit {
            Button("Edit") { edit(url) }
        }
        Button("Quick Look") { TrayQuickLook.shared.toggle(url) }
        Button("Open") { if let open { open() } else { NSWorkspace.shared.open(url) } }
        Button("Show in Finder") { NSWorkspace.shared.activateFileViewerSelecting([url]) }
        Divider()
        // spec FT-24, FT-25, FT-27
        Button("Rename") { store.fileActions.startRenaming(url) }
        let extensions = FileConversion.otherExtensions(for: url)
        if !extensions.isEmpty {
            Menu("Change Extension") {
                ForEach(extensions, id: \.self) { ext in
                    Button(".\(ext)") { store.fileActions.changeExtension(of: url, to: ext) }
                }
            }
        }
        let targets = FileConversion.targets(for: url)
        if !targets.isEmpty {
            Menu("Convert To") {
                ForEach(targets, id: \.self) { target in
                    Button(url.pathExtension.lowercased() == "gif" ? "\(target.title) (first frame)" : target.title) {
                        store.fileActions.convert(url, to: target, store: store)
                    }
                }
            }
        }
    }
}

/// Its closures always do the same, so the panel's own redraws (each frame of a side strip's
/// opening) do not build the files again (spec FT-62).
extension TrayFeatureView: @MainActor Equatable {
    static func == (left: Self, right: Self) -> Bool { left.store === right.store }
}
