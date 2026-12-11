import AppKit
import SwiftUI

/// The Tray on the large panel: a small Finder with the tray's tabs and favourite places on the
/// side, the folder's files beside them (spec FT-36…FT-42).
struct TrayBrowserView: View {
    @Bindable var store: TrayStore
    /// Opens a screenshot in the editor (spec SH-11).
    var edit: (URL) -> Void = { _ in }
    /// Back to the small Tray (spec FT-36).
    var collapse: () -> Void = {}
    /// The panel's final width: the sidebar and the grid are laid out for it at once, not on every
    /// frame of the opening (spec FT-43).
    var panelWidth: CGFloat = 0

    @Bindable private var browser = TrayBrowser.shared
    @State private var chosen: URL?
    @FocusState private var isFocused: Bool
    @Namespace private var renameSpace

    private var files: [URL] {
        guard browser.location == nil else { return browser.files }
        let query = browser.search.trimmingCharacters(in: .whitespaces)
        return query.isEmpty ? store.shownFiles : store.shownFiles.filter { $0.lastPathComponent.localizedCaseInsensitiveContains(query) }
    }

    /// Inside the side paddings.
    private var width: CGFloat { max(panelWidth - 32, 0) }
    private var sidebarWidth: CGFloat { Responsive.share(0.2, of: width, in: 130...220) }
    private var gridWidth: CGFloat { max(width - sidebarWidth - 12, 0) }

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            TrayBrowserSidebar(store: store, browser: browser)
                .frame(width: sidebarWidth)
            VStack(alignment: .leading, spacing: 10) {
                TrayBrowserHeader(browser: browser, collapse: collapse)
                grid
                    .blur(radius: store.fileActions.renamingURL == nil ? 0 : 8)
                    .allowsHitTesting(store.fileActions.renamingURL == nil)
                    .overlay {
                        if let url = store.fileActions.renamingURL {
                            TrayRenameCard(actions: store.fileActions, url: url, space: renameSpace)
                        }
                    }
                if store.fileActions.showsBar { TrayFileActionsBar(actions: store.fileActions) }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .padding(.horizontal, 16)
        .padding(.top, 6)
        .padding(.bottom, 10)
        .animation(Motion.spring, value: store.fileActions.renamingURL)
        .onAppear {
            if browser.location == nil { store.selectedFolder = nil }
            browser.appeared()
        }
    }

    private var grid: some View {
        ScrollView(.vertical) {
            Group {
                if browser.showsList {
                    LazyVStack(alignment: .leading, spacing: 2) { ForEach(files, id: \.self) { cell($0) } }
                } else {
                    LazyVGrid(columns: SharpGrid.columns(minimum: 98, spacing: 8, in: gridWidth), spacing: 10) {
                        ForEach(files, id: \.self) { cell($0) }
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .coordinateSpace(.named(TrayFileCell.gridSpace))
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

    private func cell(_ url: URL) -> some View {
        let trayItem = browser.location == nil ? store.trayItemByURL[url] : nil
        // A folder opens in place, a zip is unzipped and stepped into (spec FT-38, FT-44, FT-45).
        let opener = TrayUnzip.opener(for: url, store: store, inTray: trayItem != nil) { browser.go(to: $0) }
        let editable = ScreenshotFiles.isEditable(url) && url.deletingLastPathComponent() == ScreenshotFiles.folder
        return TrayFileCell(
            url: url, isChosen: chosen == url, isRow: browser.showsList, gridWidth: gridWidth, move: trayItem != nil,
            actions: store.fileActions, renameSpace: renameSpace,
            moved: { if let trayItem { store.remove(trayItem) } },
            open: editable ? { edit(url) } : opener,
            choose: {
                chosen = url
                isFocused = true
            },
            hovered: {
                chosen = url
                isFocused = true
                TrayQuickLook.shared.follow(url)
            }
        )
        .contextMenu {
            TrayFeatureView.fileMenu(url, store: store, edit: editable ? edit : nil, open: opener)
            Divider()
            if let trayItem {
                Button("Remove from Tray") { store.remove(trayItem) }
            } else {
                Button("Move to Trash") { browser.moveToTrash(url) }
            }
        }
    }
}
