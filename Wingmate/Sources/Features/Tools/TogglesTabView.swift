import SwiftUI

/// The quick toggles as tiles, like the Control Centre (spec QT-1…QT-3, QT-6): a click switches,
/// a drag puts a tile elsewhere (spec QT-8).
struct TogglesTabView: View {
    let toggles: QuickToggleService
    let settings: ToolsSettings
    var isActive: Bool
    /// The top-row controls' tiles, run by the notch (spec QT-13).
    var controls: NotchToggleControls?

    @State private var frames: [QuickToggle: CGRect] = [:]
    @State private var dragged: QuickToggle?
    /// Where the pointer is while dragging, and where on the tile it grabbed it (spec QT-8, QT-16).
    @State private var pointer = CGPoint.zero
    @State private var grab = CGSize.zero
    @State private var lastMove = Date.distantPast
    /// The tile under the pointer: its circle lights up like every notch button (spec QT-19).
    @State private var hovered: QuickToggle?
    /// Where the iPad, Spencer and Focus menus drop down (spec QT-14).
    @State private var anchors = Dictionary(uniqueKeysWithValues: QuickToggle.allCases.map { ($0, MenuAnchor()) })
    private static let space = "QuickToggles"
    /// The grid's width, for whole-point columns (spec D-54).
    @State private var gridWidth: CGFloat = 0
    /// The visible height, and the scrolling while a tile is held above or below it (spec QT-21).
    @State private var viewHeight: CGFloat = 0
    @State private var autoScroll: Task<Void, Never>?

    var body: some View {
        ScrollViewReader { proxy in
            grid(proxy)
        }
        // States changed elsewhere show when the tab opens (spec QT-1).
        .onAppear { toggles.refresh() }
        .onChange(of: isActive) { _, active in if active { toggles.refresh() } }
    }

    private func grid(_ proxy: ScrollViewProxy) -> some View {
        ScrollView(.vertical) {
            LazyVGrid(columns: SharpGrid.columns(minimum: 86, maximum: 140, spacing: 10, in: gridWidth, alignment: .top), spacing: 10) {
                ForEach(settings.shownToggles.filter { !$0.isNotchControl || controls != nil }) { toggle in
                    tile(toggle)
                        .offset(dragged == toggle ? followOffset(toggle) : .zero)
                        .opacity(dragged == toggle ? 0.85 : 1)
                        .scaleEffect(dragged == toggle ? 1.06 : 1)
                        // Measured outside the offset: its place in the grid, not where it is dragged.
                        // Inside it the measure moved with the offset and the two chased each other,
                        // freezing the app (spec QT-17).
                        .onGeometryChange(for: CGRect.self) { $0.frame(in: .named(Self.space)) } action: { frames[toggle] = $0 }
                        .zIndex(dragged == toggle ? 1 : 0)
                        .gesture(reorder(toggle, proxy))
                }
            }
            .padding(.top, 2)
            .frame(maxWidth: .infinity, alignment: .leading)
            .readWidth($gridWidth)
        }
        .scrollIndicators(.never)
        // Measured on the visible area, not the content: a scroll moves the tiles under a still pointer (spec QT-21).
        .coordinateSpace(name: Self.space)
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { viewHeight = $0 }
    }

    /// Held above or below the visible rows: one row further every 0.4 s while it stays there (spec QT-21).
    private func scrollIfAtEdge(_ proxy: ScrollViewProxy) {
        guard autoScroll == nil, edgeDirection != 0 else { return }
        autoScroll = Task { @MainActor in
            while !Task.isCancelled, dragged != nil, let next = nextRow(edgeDirection) {
                withAnimation(Motion.reorder) { proxy.scrollTo(next.id, anchor: edgeDirection < 0 ? .top : .bottom) }
                try? await Task.sleep(for: .milliseconds(400))
            }
            autoScroll = nil
        }
    }

    /// -1 at the top edge, 1 at the bottom edge, else 0.
    private var edgeDirection: Int {
        guard dragged != nil, viewHeight > 0 else { return 0 }
        if pointer.y < 14 { return -1 }
        if pointer.y > viewHeight - 14 { return 1 }
        return 0
    }

    /// A tile of the first row out of sight in that direction.
    private func nextRow(_ direction: Int) -> QuickToggle? {
        if direction < 0 {
            return frames.filter { $0.value.minY < -1 }.max { $0.value.minY < $1.value.minY }?.key
        }
        guard direction > 0 else { return nil }
        return frames.filter { $0.value.maxY > viewHeight + 1 }.min { $0.value.minY < $1.value.minY }?.key
    }

    private func tile(_ toggle: QuickToggle) -> some View {
        let isOn = toggle.isNotchControl ? controls?.isOn(toggle) ?? false : toggles.isOn(toggle)
        let needsSetup = toggles.needsSetup(toggle)
        // An on tile hovers to a lighter blue, not a white layer (spec D-45).
        let accentHover = isOn && !toggle.isAction
        return VStack(spacing: 6) {
            Image(systemName: toggle.symbol(isOn: isOn))
                .font(.notch(size: 15, weight: .semibold))
                .foregroundStyle(isOn ? Color.white : Color.white.opacity(needsSetup ? 0.35 : 0.85))
                .frame(width: 38, height: 38)
                .background(Circle().fill(isOn && !toggle.isAction ? Theme.blue : Theme.fill)
                    .brightness(accentHover && hovered == toggle ? 0.15 : 0))
                .overlay(Circle().fill(Color.white.opacity(hovered == toggle && !needsSetup && !accentHover ? 0.08 : 0)))
                .animation(Motion.hover, value: hovered)
            Text(toggle.shownTitle)
                .font(.notch(size: 10, weight: .medium))
                .foregroundStyle(.white.opacity(needsSetup ? 0.4 : 0.8))
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
            // A fixed line for the note, so showing one does not push the row down (spec QT-11).
            Text(detail(toggle, needsSetup: needsSetup) ?? " ")
                .font(.notch(size: 9, weight: isConfirming(toggle) ? .semibold : .regular))
                .foregroundStyle(isConfirming(toggle) ? Theme.red : .white.opacity(0.45))
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity)
        .background { if toggle.opensMenu, let anchor = anchors[toggle] { MenuAnchorView(anchor: anchor) } }
        .contentShape(Rectangle())
        .onHover { inside in
            if inside { hovered = toggle } else if hovered == toggle { hovered = nil }
        }
        .onTapGesture { press(toggle, needsSetup: needsSetup) }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { press(toggle, needsSetup: needsSetup) }
        .help(needsSetup ? "Choose its two Shortcuts in Settings › Tools › Quick toggles" : "\(toggle.shownTitle) (drag to reorder)")
        .contextMenu {
            if toggle == .keepAwake { KeepAwakeMenuItems(keepAwake: .shared) }
            // The shortcut put here from the Shortcuts module (spec AK-13).
            if toggle == .shortcut { Button("Remove from Tools") { AppleShortcutsStore.shared.setToolsShortcut(nil) } }
        }
    }

    /// A click on a tile: the notch runs its own controls (spec QT-13).
    private func press(_ toggle: QuickToggle, needsSetup: Bool) {
        guard !needsSetup else { return }
        if toggle.isNotchControl {
            controls?.perform(toggle, anchors[toggle]?.view)
        } else {
            toggles.toggle(toggle)
        }
    }

    /// Dragging a tile over another one puts it there; the order is the settings' one (spec QT-8).
    /// The tile follows the pointer in any direction, across too, and on release lands on the
    /// tile under the pointer, even when the last move waited for the tiles to slide (spec QT-16).
    private func reorder(_ toggle: QuickToggle, _ proxy: ScrollViewProxy) -> some Gesture {
        DragGesture(minimumDistance: 6, coordinateSpace: .named(Self.space))
            .onChanged { value in
                if dragged != toggle {
                    dragged = toggle
                    let frame = frames[toggle] ?? .zero
                    grab = CGSize(width: value.startLocation.x - frame.midX, height: value.startLocation.y - frame.midY)
                }
                pointer = value.location
                scrollIfAtEdge(proxy)
                // A pause after each move, while the tiles slide calmly, so it does not swing back (spec QT-18).
                guard Date().timeIntervalSince(lastMove) > 0.4, let target = target(at: value.location, for: toggle) else { return }
                lastMove = Date()
                withAnimation(Motion.reorder) { settings.moveToggle(toggle, onto: target) }
            }
            .onEnded { value in
                if let target = target(at: value.location, for: toggle) {
                    withAnimation(Motion.reorder) { settings.moveToggle(toggle, onto: target) }
                }
                withAnimation(Motion.reorder) { dragged = nil }
                autoScroll?.cancel()
                autoScroll = nil
            }
    }

    /// The tile under the pointer, or the nearest one when it is in a gap between tiles.
    private func target(at location: CGPoint, for toggle: QuickToggle) -> QuickToggle? {
        let others = frames.filter { $0.key != toggle }
        if let hit = others.first(where: { $0.value.contains(location) }) { return hit.key }
        let distance = { (frame: CGRect) in hypot(frame.midX - location.x, frame.midY - location.y) }
        let near = others.min { distance($0.value) < distance($1.value) }
        guard let near, distance(near.value) < near.value.width * 0.6 else { return nil }
        return near.key
    }

    /// The dragged tile under the pointer, wherever its own place has moved to.
    private func followOffset(_ toggle: QuickToggle) -> CGSize {
        guard let frame = frames[toggle] else { return .zero }
        return CGSize(width: pointer.x - grab.width - frame.midX, height: pointer.y - grab.height - frame.midY)
    }

    /// Empty Trash waits for its second click: the note is red (spec QT-11).
    private func isConfirming(_ toggle: QuickToggle) -> Bool {
        toggle == .emptyTrash && toggles.notes[toggle] == QuickToggleService.clickAgain
    }

    /// The shortcut's run: running, done or failed, as on its tile in the module (spec AK-2, AK-13).
    private static func shortcutNote() -> String? {
        let store = AppleShortcutsStore.shared
        guard let id = store.toolsShortcut?.id else { return nil }
        switch store.states[id] {
        case .running: return "Running…"
        case .done: return "Done"
        case .failed: return "Failed"
        case nil: return nil
        }
    }

    private func detail(_ toggle: QuickToggle, needsSetup: Bool) -> String? {
        if needsSetup { return "Set up in Settings" }
        if let note = toggles.notes[toggle] { return note }
        if toggle == .shortcut { return Self.shortcutNote() }
        guard toggle == .keepAwake, toggles.isOn(.keepAwake) else { return nil }
        if toggles.keepAwakeUntilTimerEnds { return "Until a timer ends" }
        if KeepAwake.shared.length == .untilSessionsEnd { return "Until session ends" }
        if let until = toggles.keepAwakeUntil { return "Until \(until.formatted(date: .omitted, time: .shortened))" }
        return nil
    }
}
