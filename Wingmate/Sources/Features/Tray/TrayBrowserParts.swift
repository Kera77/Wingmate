import AppKit
import SwiftUI

/// The browser's side list: the tray's tabs, then the favourite places (spec FT-37).
struct TrayBrowserSidebar: View {
    @Bindable var store: TrayStore
    @Bindable var browser: TrayBrowser
    @AppStorage("folded.tray.favourites") private var foldsFavourites = false
    @AppStorage("folded.tray.locations") private var foldsLocations = false

    var body: some View {
        ScrollView(.vertical) {
            VStack(alignment: .leading, spacing: 2) {
                row("Tray", dot: store.colour(ofFixed: "tray"), url: nil)
                if store.showsScreenshots {
                    row("Screenshots", dot: store.colour(ofFixed: "screenshots"), url: ScreenshotFiles.folder)
                }
                ForEach(store.folders) { folder in
                    row(folder.name, dot: folder.colour, url: store.url(of: folder))
                }
                HStack(spacing: 0) {
                    heading("Favourites", isFolded: $foldsFavourites)
                    // A folder joins the Finder's favourites too (spec FT-54).
                    Button(action: browser.chooseFavourite) {
                        Image(systemName: "plus").font(.notch(size: 10, weight: .semibold)).frame(width: 18, height: 16)
                    }
                    .buttonStyle(.notch)
                    .foregroundStyle(Color.white.level(0.6))
                    .padding(.top, 10)
                    .padding(.trailing, 4)
                    .help("Add a folder to Favourites")
                }
                ForEach(foldsFavourites ? [] : browser.favourites, id: \.url) { place in
                    row(place.title, symbol: place.symbol, url: place.url)
                        .contextMenu {
                            Button("Remove from Favourites") { browser.removeFavourite(place.url) }
                        }
                }
                heading("Locations", isFolded: $foldsLocations)
                ForEach(foldsLocations ? [] : TrayBrowser.locations, id: \.url) { place in
                    row(place.title, symbol: place.symbol, url: place.url)
                        .overlay(alignment: .trailing) { if place.url == TrayBrowser.trash { EmptyTrashButton() } }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .scrollIndicators(.never)
        // A folder dropped here becomes a tab (spec FT-37).
        .dropDestination(for: URL.self) { urls, _ in
            urls.forEach(store.attach)
            return true
        }
    }

    private func heading(_ title: String, isFolded: Binding<Bool>) -> some View {
        FoldingHeader(title: title, isFolded: isFolded)
            .padding(.top, 10)
            .padding(.leading, 8)
    }

    private func row(_ title: String, dot: Int? = nil, symbol: String? = nil, url: URL?) -> some View {
        let isOn = browser.location?.standardizedFileURL == url?.standardizedFileURL
        return Button {
            if url == nil { store.selectedFolder = nil }
            browser.go(to: url)
        } label: {
            HStack(spacing: 7) {
                if let dot {
                    Circle().fill(TrayFeatureView.dotColour(dot)).frame(width: 7, height: 7).frame(width: 14)
                } else if let symbol {
                    Image(systemName: symbol).font(.notch(size: 11)).frame(width: 14)
                }
                Text(title).font(.notch(size: 12, weight: .medium)).lineLimit(1)
                Spacer(minLength: 0)
            }
            .foregroundStyle(isOn ? Color.black : Color.white)
            .padding(.horizontal, 8)
            .frame(height: 24)
            .background(RoundedRectangle(cornerRadius: AppleStyle.corner(6), style: .continuous).fill(isOn ? Color.white : .clear))
            .contentShape(Rectangle())
        }
        .buttonStyle(.notch)
        .notchHover(.rounded(AppleStyle.corner(6)))
    }
}

/// Beside the Trash: the quick toggles' Empty Trash, red until its second click (spec FT-57).
private struct EmptyTrashButton: View {
    private let toggles = QuickToggleService.shared

    var body: some View {
        let asks = toggles.notes[.emptyTrash] == QuickToggleService.clickAgain
        let help = asks ? QuickToggleService.clickAgain : QuickToggle.emptyTrash.title
        Button { toggles.toggle(.emptyTrash) } label: {
            Group {
                if asks { Text("Empty?") } else { Image(systemName: QuickToggle.emptyTrash.symbol(isOn: false)) }
            }
            .font(.notch(size: 10, weight: .semibold))
            .foregroundStyle(.white)
            .padding(.horizontal, 6)
            .frame(height: 18)
            .background(Capsule().fill(asks ? Color.red : Color(white: 0.35)))
            .contentShape(Capsule())
        }
        .buttonStyle(.notch)
        .padding(.trailing, 4)
        .animation(Motion.quick, value: asks)
        .help(help)
        .accessibilityLabel(help)
        .accessibilityIdentifier("tray.emptyTrash")
    }
}

/// Back, forward, the path, the search, sorting and the layout (spec FT-38…FT-40).
struct TrayBrowserHeader: View {
    @Bindable var browser: TrayBrowser
    var collapse: () -> Void

    var body: some View {
        HStack(spacing: 6) {
            CalendarIconButton(symbol: "chevron.left", help: "Back (⌘[)", action: browser.goBack)
                .keyboardShortcut("[", modifiers: .command)
                .disabled(browser.backStack.isEmpty)
            CalendarIconButton(symbol: "chevron.right", help: "Forward (⌘])", action: browser.goForward)
                .keyboardShortcut("]", modifiers: .command)
                .disabled(browser.forwardStack.isEmpty)
            CalendarIconButton(symbol: "chevron.up", help: "Enclosing folder (⌘↑)", action: browser.goUp)
                .keyboardShortcut(.upArrow, modifiers: .command)
                .disabled(browser.location == nil)
            crumbs
                .frame(maxWidth: .infinity, alignment: .leading)
            SettingsSearchField(text: $browser.search, prompt: "Search")
                .font(.notch(size: 11))
                .frame(width: 150)
            Menu {
                Picker("Sort by", selection: $browser.sort) {
                    ForEach(TrayBrowserSort.allCases, id: \.self) { Text($0.title).tag($0) }
                }
                .pickerStyle(.inline)
            } label: {
                Image(systemName: "arrow.up.arrow.down").font(.notch(size: 10, weight: .semibold))
            }
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .fixedSize()
            .help("Sort by \(browser.sort.title)")
            CapsulePicker(items: [false, true], selection: $browser.showsList) { $0 ? "List" : "Tiles" }
            CalendarIconButton(symbol: "arrow.down.right.and.arrow.up.left", help: "Small Tray", action: collapse)
        }
    }

    /// The last few folders of the path, each one a jump (spec FT-38).
    private var crumbs: some View {
        HStack(spacing: 3) {
            if let location = browser.location {
                ForEach(TrayBrowser.crumbs(of: location).suffix(4), id: \.self) { folder in
                    if folder != location.standardizedFileURL {
                        Button(folder.lastPathComponent) { browser.go(to: folder) }.buttonStyle(.plain)
                        Image(systemName: "chevron.compact.right").foregroundStyle(Color.white.level(0.35))
                    } else {
                        Text(folder.lastPathComponent).foregroundStyle(.white)
                    }
                }
            } else {
                Text("Tray").foregroundStyle(.white)
            }
        }
        .font(.notch(size: 11, weight: .semibold))
        .foregroundStyle(Color.white.level(0.6))
        .lineLimit(1)
    }
}
