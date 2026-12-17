import AppKit
import SwiftUI

/// What the search reaches besides the services (spec SF-6).
struct SearchActions {
    let isEnabled: (FeatureID) -> Bool
    let open: (FeatureID) -> Void
    let showSettings: (SettingsTab) -> Void
    let close: () -> Void
}

/// One search field over everything Wingmate knows (spec SF-1…SF-7), results grouped by where they come from.
struct SearchFeatureView: View {
    let services: HomeTileServices
    let isActive: Bool
    let actions: SearchActions

    @State var text = ""
    @State var apps: [InstalledApp] = []
    @State var files: [URL] = []
    /// The chosen result; nil or gone: the first (spec SF-5).
    @State private var chosen: String?
    @FocusState private var isFocused: Bool
    /// The text the files shown belong to; another one is still being looked up.
    @State private var lookedUp = ""
    @Environment(\.pinNotch) private var pinNotch
    private let fit = SearchFit.shared

    var body: some View {
        let sections = sections
        let isLooking = !SearchQuery(text).isEmpty && lookedUp != text
        VStack(spacing: 10) {
            field(sections, foundNothing: sections.isEmpty && !isLooking && !SearchQuery(text).isEmpty)
            if fit.showsResults { list(sections).transition(.opacity) }
        }
        .padding(.top, 4)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        // Only the field until something is found; between two searches the panel keeps its size (spec SF-8).
        .onChange(of: [sections.isEmpty, isLooking]) {
            if !sections.isEmpty { show(results: true) } else if !isLooking { show(results: false) }
        }
        // The panel may shrink away from under the pointer: typing holds it until a click outside (spec SF-8).
        .onChange(of: text) { if !text.isEmpty { pinNotch() } }
        .onDisappear { fit.showsResults = false }
        .task(id: isActive) {
            text = ""
            files = []
            guard isActive else { return }
            isFocused = true
            apps = await Task.detached { InstalledApps.scan() }.value
            // Notes is only asked once its module was used: no permission prompt from here.
            if actions.isEnabled(.notes), services.notes.selectedFolderID != nil { services.notes.activate() }
            let shortcuts = AppleShortcutsStore.shared
            if actions.isEnabled(.appleShortcuts), shortcuts.isStale { await shortcuts.refresh() }
        }
        .task(id: text) {
            chosen = nil
            let query = SearchQuery(text)
            guard !query.isEmpty else {
                files = []
                lookedUp = text
                return
            }
            // Once the typing rests (spec SF-4).
            try? await Task.sleep(for: .milliseconds(150))
            guard !Task.isCancelled else { return }
            let found = await Task.detached { SearchFiles.find(query) }.value
            guard !Task.isCancelled else { return }
            files = found
            lookedUp = text
        }
    }

    private func show(results: Bool) {
        guard fit.showsResults != results else { return }
        withAnimation(NotchController.animation) { fit.showsResults = results }
    }

    // MARK: - Field

    private func field(_ sections: [SearchSection], foundNothing: Bool) -> some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass")
                .font(.notch(size: 14, weight: .medium))
                .foregroundStyle(Color.white.level(0.7))
            TextField("Search", text: $text)
                .textFieldStyle(.plain)
                .font(.notch(size: 15))
                .foregroundStyle(.white)
                .focused($isFocused)
                .accessibilityIdentifier("search.field")
                .onSubmit { if let result = current(sections) { run(result) } }
                .onKeyPress(.downArrow) { step(1, in: sections) }
                .onKeyPress(.upArrow) { step(-1, in: sections) }
            if foundNothing {
                Text("No results").font(.notch(size: 11)).foregroundStyle(Color.white.level(0.5)).fixedSize()
            }
            if !text.isEmpty {
                Button { text = "" } label: { Image(systemName: "xmark.circle.fill").font(.notch(size: 13)) }
                    .buttonStyle(.notch)
                    .foregroundStyle(Color.white.level(0.5))
                    .accessibilityLabel("Clear")
            }
        }
        .padding(.horizontal, 14)
        .frame(height: SearchFit.fieldHeight)
        .background(Capsule().fill(Color.white.level(0.12)))
        .overlay(Capsule().strokeBorder(Color.white.level(0.08)))
    }

    private func current(_ sections: [SearchSection]) -> SearchResult? {
        let all = sections.flatMap(\.results)
        return all.first { $0.id == chosen } ?? all.first
    }

    private func step(_ offset: Int, in sections: [SearchSection]) -> KeyPress.Result {
        let all = sections.flatMap(\.results)
        guard !all.isEmpty else { return .ignored }
        let index = all.firstIndex { $0.id == chosen } ?? 0
        chosen = all[min(max(index + offset, 0), all.count - 1)].id
        return .handled
    }

    // MARK: - Results

    private func list(_ sections: [SearchSection]) -> some View {
        let selected = current(sections)?.id
        return ScrollViewReader { proxy in
            ScrollView(.vertical) {
                LazyVStack(alignment: .leading, spacing: 2) {
                    ForEach(sections) { section in
                        Text(section.source.title)
                            .font(.notch(size: 11, weight: .semibold))
                            .foregroundStyle(Color.white.level(0.5))
                            .padding(.leading, 8)
                            .padding(.top, 6)
                            .accessibilityAddTraits(.isHeader)
                        ForEach(section.results) { result in
                            SearchRow(result: result, isSelected: result.id == selected) { run(result) }
                                .contextMenu { menu(result) }
                                .id(result.id)
                        }
                    }
                }
            }
            .scrollIndicators(.never)
            .accessibilityIdentifier("search.results")
            .onChange(of: chosen) { _, new in if let new { proxy.scrollTo(new) } }
        }
    }

    @ViewBuilder private func menu(_ result: SearchResult) -> some View {
        switch result.action {
        case .file(let url):
            Button("Show in Finder") {
                NSWorkspace.shared.activateFileViewerSelecting([url])
                actions.close()
            }
        case .paste(let item):
            Button("Copy") { services.clipboard.copy(item) }
        default:
            EmptyView()
        }
    }
}
