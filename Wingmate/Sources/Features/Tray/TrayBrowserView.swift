import AppKit
import SwiftUI

/// The Tray on the large panel: a small Finder with the tray's tabs and favourite places on the
/// side, the folder's files beside them (spec FT-36…FT-42).
struct TrayBrowserView: View {
    @Bindable var store: TrayStore
    /// Opens a screenshot in the editor (spec SH-11).
    var edit: (URL) -> Void = { _ in }
    /// Sends files with AirDrop, from its strip while a file is dragged (spec FT-64).
    var airDrop: ([URL]) -> Void = { _ in }
    /// Back to the small Tray (spec FT-36).
    var collapse: () -> Void = {}
    /// The panel's final width: the sidebar and the grid are laid out for it at once, not on every
    /// frame of the opening (spec FT-43).
    var panelWidth: CGFloat = 0

    @Bindable private var browser = TrayBrowser.shared
    @State private var chosen: URL?
    @State private var enlarged: URL?
    @FocusState private var isFocused: Bool
    @Namespace private var renameSpace

    private var files: [URL] {
        guard browser.location == nil else { return browser.files }
        let query = browser.search.trimmingCharacters(in: .whitespaces)
        return query.isEmpty ? store.shownFiles : store.shownFiles.filter { $0.lastPathComponent.localizedCaseInsensitiveContains(query) }
    }

    /// On the Tray's own tab an opened folder's contents are not the tray's, so they cannot be picked (spec FT-59).
    private var selectable: [URL] {
        let visible = browser.showsList ? browser.rows.map(\.url) : files
        return browser.location == nil ? visible.filter { store.trayItemByURL[$0] != nil } : visible
    }

    /// Inside the page's margins and its own paddings: any wider, it pushes the column on its right out of the panel (spec FT-64).
    private var width: CGFloat { max(panelWidth - 2 * NotchView.pageMargin - 32, 0) }
    private var sidebarWidth: CGFloat { Responsive.share(0.2, of: width, in: 130...220) }
    private var gridWidth: CGFloat { max(width - sidebarWidth - 12, 0) }
    private var columns: TrayColumns { TrayColumns(widths: browser.columnWidths, in: gridWidth) }

    var body: some View {
        TrayDragFrame(store: store, isLarge: true, airDrop: airDrop) { module }
    }

    private var module: some View {
        HStack(alignment: .top, spacing: 12) {
            TrayBrowserSidebar(store: store, browser: browser)
                .frame(width: sidebarWidth)
            VStack(alignment: .leading, spacing: 10) {
                TrayBrowserHeader(browser: browser, collapse: collapse)
                VStack(spacing: 2) {
                    if browser.showsList { TrayListHeader(browser: browser, columns: columns) }
                    grid
                }
                    .blur(radius: store.fileActions.renamingURL == nil ? 0 : 8)
                    .allowsHitTesting(store.fileActions.renamingURL == nil)
                    .overlay {
                        if let url = store.fileActions.renamingURL {
                            TrayRenameCard(actions: store.fileActions, url: url, space: renameSpace)
                        }
                    }
                if !store.selection.isEmpty { TraySelectionBar(store: store) }
                if store.fileActions.showsBar { TrayFileActionsBar(actions: store.fileActions) }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .padding(.horizontal, 16)
        .padding(.top, 6)
        .padding(.bottom, 10)
        .animation(Motion.spring, value: store.fileActions.renamingURL)
        .animation(Motion.quick, value: store.selection.isEmpty)
        .onChange(of: selectable, initial: true) { store.selection.show(selectable, isTray: browser.location == nil) }
        .onChange(of: browser.location) {
            store.selection.clear()
            store.selection.show(selectable, isTray: browser.location == nil)
        }
        .onDisappear { store.selection.clear() }
        .onChange(of: store.shownFiles, initial: true) { browser.trayFiles = store.shownFiles }
        .onAppear {
            if browser.location == nil { store.selectedFolder = nil }
            browser.appeared()
        }
    }

    private var grid: some View {
        ScrollView(.vertical) {
            Group {
                if browser.showsList {
                    LazyVStack(alignment: .leading, spacing: 0) { ForEach(browser.rows, id: \.url) { row($0) } }
                } else {
                    let tiles = TrayTiles(in: gridWidth, files: files, wide: enlarged)
                    LazyVGrid(columns: tiles.columns, spacing: 10) {
                        ForEach(Array(files.enumerated()), id: \.element) { index, url in
                            cell(url, nameWidth: tiles.nameWidth(at: index)).trayTile(tiles, at: index)
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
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
                    symbol: browser.search.isEmpty ? "folder" : "magnifyingglass",
                    text: !browser.search.isEmpty ? "Nothing found." : browser.location == nil
                        ? "Drop files on the notch to keep them here." : "This folder is empty."
                )
            }
        }
        .contentShape(Rectangle())
        .contextMenu {
            if browser.location != nil {
                Button("New Folder") { browser.newFolder(actions: store.fileActions) }
            }
        }
        .dropDestination(for: URL.self) { urls, _ in
            if browser.location == nil { store.add(urls) } else { browser.put(urls, move: NSEvent.modifierFlags.contains(.option)) }
            return true
        }
    }

    /// A list row: indented by its depth, a folder's arrow before the icon (spec FT-53).
    private func row(_ entry: TrayBrowserEntry) -> some View {
        let lead = CGFloat(entry.depth) * TrayColumns.indent + TrayColumns.arrow
        let isOpen = browser.expanded.contains(entry.url.standardizedFileURL)
        return HStack(spacing: 0) {
            Color.clear.frame(width: lead - TrayColumns.arrow)
            Group {
                if entry.isFolder {
                    Button { browser.toggle(entry.url) } label: {
                        Image(systemName: "chevron.right")
                            .font(.notch(size: 9, weight: .bold))
                            .foregroundStyle(Color.white.level(0.6))
                            .rotationEffect(.degrees(isOpen ? 90 : 0))
                            .frame(width: TrayColumns.arrow, height: 20)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .help(isOpen ? "Collapse" : "Expand")
                } else {
                    Color.clear
                }
            }
            .frame(width: TrayColumns.arrow)
            cell(entry.url, details: entry, lead: lead)
        }
    }

    private func cell(_ url: URL, details: TrayBrowserEntry? = nil, lead: CGFloat = 0, nameWidth: CGFloat = 90) -> some View {
        let trayItem = browser.location == nil ? store.trayItemByURL[url] : nil
        // A folder opens in place, a zip is unzipped and stepped into (spec FT-38, FT-44, FT-45).
        let opener = TrayUnzip.opener(for: url, store: store, inTray: trayItem != nil) { browser.go(to: $0) }
        let editable = ScreenshotFiles.isEditable(url) && url.deletingLastPathComponent() == ScreenshotFiles.folder
        return TrayFileCell(
            url: url, isChosen: chosen == url, isEnlarged: enlarged == url, nameWidth: nameWidth,
            selection: store.selection, isRow: browser.showsList, columns: details == nil ? nil : columns,
            details: details, lead: lead, move: trayItem != nil,
            actions: store.fileActions, renameSpace: renameSpace,
            moved: { if let trayItem { store.remove(trayItem) } },
            open: editable ? { edit(url) } : opener,
            choose: {
                chosen = url
                withAnimation(Motion.quick) { enlarged = enlarged == url ? nil : url }
                isFocused = true
            },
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
                TrayFeatureView.fileMenu(url, store: store, edit: editable ? edit : nil, open: opener)
                if TrayUnzip.isFolder(url) {
                    Button(browser.isFavourite(url) ? "Remove from Favourites" : "Add to Favourites") {
                        browser.isFavourite(url) ? browser.removeFavourite(url) : browser.addFavourite(url)
                    }
                }
                Divider()
                if let trayItem {
                    Button("Remove from Tray") { store.remove(trayItem) }
                } else {
                    Button("Move to Trash") { store.moveToTrash([url]) }
                }
            }
        }
    }
}

/// Like the small Tray's (spec FT-62).
extension TrayBrowserView: @MainActor Equatable {
    static func == (left: Self, right: Self) -> Bool { left.store === right.store && left.panelWidth == right.panelWidth }
}
