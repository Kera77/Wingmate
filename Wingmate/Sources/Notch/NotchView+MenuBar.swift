import SwiftUI

// MARK: - Menu bar (spec M-1…M-5)

extension NotchView {
    var sideWidth: CGFloat {
        // The Tray's side strips leave the top row as it was (spec FT-34).
        (model.openSize.width - model.traySides.left - model.traySides.right - geometry.notchSize.width) / 2
    }

    /// The top row's sides keep the normal panel's width beside the notch, however large the
    /// module grows (spec M-30).
    var anchoredSideWidth: CGFloat {
        min(sideWidth, (geometry.expandedSize.width - geometry.notchSize.width) / 2)
    }

    var menuBar: some View {
        HStack(spacing: 0) {
            Spacer(minLength: 0)
            FeatureSwitcher(
                features: settings.listedFeatures,
                selected: model.isShowingSettings || model.isShowingToggles ? nil : settings.hostFeature(of: model.currentFeature),
                side: anchoredSideWidth, isOpen: model.isExpanded, waitsForIcons: model.reveal.modulesFly
            ) { feature in
                withAnimation(NotchController.animation) { model.select(feature) }
            } move: { feature, index in
                settings.moveActiveFeature(feature, toActiveIndex: index)
            }
            .padding(.leading, FeatureSwitcher.leading)
            .frame(width: anchoredSideWidth, alignment: .leading)

            Color.clear.frame(width: geometry.notchSize.width)

            // Right side of the notch: settings; later also status (volume/brightness HUD).
            TrailingControls(
                tablets: tablets,
                followsMouse: settings.focusFollowsMouse,
                toggleFollowsMouse: { settings.focusFollowsMouse.toggle() },
                isKeyboardLocked: keyboardLock.isLocked,
                toggleKeyboardLock: { keyboardLock.toggle() },
                isPinned: model.isPinned,
                isShowingSettings: model.isShowingSettings,
                isShowingToggles: model.isShowingToggles,
                isShowingCleaner: model.showsCleaner && model.currentFeature == .stats,
                showsHelp: settings.isEnabled(.claudeChat),
                isShowingHelp: !model.isShowingSettings && !model.isShowingToggles
                    && model.currentFeature == .claudeChat && chat.isHelpShown,
                openHelp: { [model, chat] in
                    // A new Wingmate Help chat in the AI module (spec AI-28).
                    withAnimation(NotchController.animation) { model.select(.claudeChat, exact: true) }
                    chat.startHelp()
                },
                togglePin: { model.isPinned.toggle() },
                toggleSettings: toggleSettings,
                toggleToggles: toggleQuickToggles,
                toggleCleaner: { [model] in
                    withAnimation(NotchController.animation) {
                        if model.showsCleaner { model.closeCleaner() } else { model.openCleaner() }
                    }
                }
            )
            .padding(.trailing, 14)
                .frame(width: anchoredSideWidth, alignment: .trailing)
            Spacer(minLength: 0)
        }
        .frame(height: geometry.menuBarHeight)
        // One side strip open: the row stays around the notch (spec FT-60).
        // Not rounded: half a point here makes up for the panel's own while it grows.
        .offset(x: -model.traySides.offset)
    }
}

/// Lock and gear on the right of the panel's top row (spec C-1, SZ-8).
/// Sizes of the controls right of the notch: seven buttons fit beside even the smallest panel (spec SL-1).
enum TrailingControlsMetrics {
    static let buttonWidth: CGFloat = 24
    static let buttonCount = 7
    static let spacing: CGFloat = 2
    /// The capsule's padding and the margin at the panel's edge.
    static let insets: CGFloat = 2 * 3 + 14

    static var width: CGFloat {
        CGFloat(buttonCount) * buttonWidth + CGFloat(buttonCount - 1) * spacing + insets
    }
}

struct TrailingControls: View {
    var tablets: TabletDisplayService
    let followsMouse: Bool
    let toggleFollowsMouse: () -> Void
    let isKeyboardLocked: Bool
    let toggleKeyboardLock: () -> Void
    let isPinned: Bool
    let isShowingSettings: Bool
    let isShowingToggles: Bool
    let isShowingCleaner: Bool
    let showsHelp: Bool
    let isShowingHelp: Bool
    let openHelp: () -> Void
    let togglePin: () -> Void
    let toggleSettings: () -> Void
    let toggleToggles: () -> Void
    let toggleCleaner: () -> Void

    private let layout = TopRowLayout.shared
    @State private var dragged: TopRowControl?
    @State private var dragOffset: CGFloat = 0
    @State private var contentWidth: CGFloat = 0
    @State private var availableWidth: CGFloat = 0
    private static let space = "TrailingControls"
    private static var step: CGFloat { TrailingControlsMetrics.buttonWidth + TrailingControlsMetrics.spacing }

    var body: some View {
        let shown = layout.visible.filter { $0 != .help || showsHelp }
        let scrolling = shown.filter { !$0.isPinnedRight }
        let pinned = shown.filter(\.isPinnedRight)
        HStack(spacing: TrailingControlsMetrics.spacing) {
            // Too many buttons beside the notch: the others scroll, Settings stays (spec TS-1, FC-8).
            // One scroll view that is always there: swapping a plain row for it when the panel got
            // narrower left an empty gap for a moment (spec TS-3).
            let overflows = contentWidth > availableWidth + 0.5
            ScrollViewReader { proxy in
                ScrollView(.horizontal, showsIndicators: false) {
                    row(scrolling, in: shown).readWidth($contentWidth)
                }
                .scrollDisabled(!overflows)
                .defaultScrollAnchor(.trailing)
                .frame(maxWidth: contentWidth > 0 ? contentWidth : nil)
                .readWidth($availableWidth)
                .mask(
                    LinearGradient(stops: [.init(color: overflows ? .clear : .black, location: 0),
                                           .init(color: .black, location: overflows ? 0.12 : 0)],
                                   startPoint: .leading, endPoint: .trailing)
                )
                .onChange(of: availableWidth) { keepTrailing(scrolling, proxy) }
                .onChange(of: contentWidth) { keepTrailing(scrolling, proxy) }
            }
            row(pinned, in: shown)
        }
        .coordinateSpace(name: Self.space)
        .padding(3)
        .background(Capsule(style: .continuous).fill(Color.white.level(0.1)))
    }

    /// The row stays scrolled to its notch-side end as the panel's width changes.
    private func keepTrailing(_ controls: [TopRowControl], _ proxy: ScrollViewProxy) {
        guard dragged == nil, let last = controls.last else { return }
        proxy.scrollTo(last, anchor: .trailing)
    }

    private func row(_ controls: [TopRowControl], in shown: [TopRowControl]) -> some View {
        HStack(spacing: TrailingControlsMetrics.spacing) {
            ForEach(controls, id: \.self) { control in
                let index = shown.firstIndex(of: control) ?? 0
                button(control)
                    .sharpOffset(x: offset(of: index, control: control, in: shown))
                    .zIndex(control == dragged ? 1 : 0)
                    .simultaneousGesture(reorder(control, in: shown))
            }
        }
    }

    @ViewBuilder private func button(_ control: TopRowControl) -> some View {
        switch control {
        case .tablet:
            // An iPad as a display (spec TB-1).
            TabletMenu(service: tablets)
        case .spencer:
            // Spencer's window layouts, switched by the displays (spec SL-1).
            SpencerMenu(service: .shared)
        case .followMouse:
            // Focus follows mouse on and off (spec F-9): blue while on.
            iconButton(control.symbol, isOn: followsMouse, action: toggleFollowsMouse)
        case .keyboardLock:
            // Blocks the keyboard for cleaning (spec KL-1): grey when off, blue when on.
            iconButton(control.symbol, isOn: isKeyboardLocked, action: toggleKeyboardLock)
        case .pin:
            PinButton(isPinned: isPinned, action: togglePin)
        case .keepAwake:
            // Click on and off, right-click or hold for how long (spec KA-1…KA-3).
            KeepAwakeButton()
        case .focus:
            // Every Focus, then its length (spec FC-1, FC-2).
            FocusMenu(service: .shared)
        case .automations:
            // All rules on or off, each rule, the settings page (spec AU-10).
            AutomationMenu(service: .shared) {
                UserDefaults.standard.set(SettingsTab.automations.rawValue, forKey: "settingsLastTab")
                if !isShowingSettings { toggleSettings() }
            }
        case .cleaner, .toggles, .help, .settings:
            let page = page(of: control)
            pageButton(control, isShowing: page.isShowing, action: page.action)
        }
    }

    /// The buttons that show a page in place of the module: the Cleaner on the Stats (spec TT-9),
    /// only the quick toggles (spec QT-6), Wingmate Help in the AI module (spec AI-28), Settings.
    private func page(of control: TopRowControl) -> (isShowing: Bool, action: () -> Void) {
        switch control {
        case .cleaner: (isShowingCleaner, toggleCleaner)
        case .toggles: (isShowingToggles, toggleToggles)
        case .help: (isShowingHelp, openHelp)
        default: (isShowingSettings, toggleSettings)
        }
    }

    /// A button that shows a page in place of the module, highlighted while it shows. The Cleaner's
    /// drive rests as grey as the iPad, Spencer and lock buttons (spec TT-32).
    private func pageButton(_ control: TopRowControl, isShowing: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            TopRowIcon(control: control, size: 12, weight: .semibold)
                .frame(width: TrailingControlsMetrics.buttonWidth, height: 22)
                .foregroundStyle(isShowing ? Color.white : Color.white.level(control == .cleaner ? 0.45 : 0.7))
                .background(Capsule(style: .continuous).fill(isShowing ? Color.white.level(0.22) : .clear))
                .contentShape(Rectangle())
        }
        .buttonStyle(.notch)
        .notchHover(.capsule)
        .help(control == .help ? "Ask about Wingmate" : "")
        .accessibilityLabel(control.title)
        .accessibilityIdentifier("top." + control.rawValue)
    }

    private func iconButton(_ symbol: String, isOn: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.notch(size: 12, weight: .semibold))
                .frame(width: TrailingControlsMetrics.buttonWidth, height: 22)
                .foregroundStyle(isOn ? ClaudeUsageView.blue : Color.white.level(0.45))
                .contentShape(Rectangle())
        }
        .buttonStyle(.notch)
        .notchHover(.capsule)
    }

    private func offset(of index: Int, control: TopRowControl, in shown: [TopRowControl]) -> CGFloat {
        if control == dragged { return dragOffset }
        guard let dragged, let from = shown.firstIndex(of: dragged) else { return 0 }
        let target = Self.target(from: from, offset: dragOffset, count: shown.count)
        if target > from, index > from, index <= target { return -Self.step }
        if target < from, index >= target, index < from { return Self.step }
        return 0
    }

    static func target(from: Int, offset: CGFloat, count: Int) -> Int {
        min(max(from + Int((offset / step).rounded()), 0), max(count - 1, 0))
    }

    /// Command-drag reorders, like the module icons (spec M-11).
    private func reorder(_ control: TopRowControl, in shown: [TopRowControl]) -> some Gesture {
        DragGesture(minimumDistance: 3, coordinateSpace: .named(Self.space))
            .onChanged { value in
                if dragged == nil {
                    guard NSEvent.modifierFlags.contains(.command) else { return }
                    dragged = control
                }
                guard dragged == control else { return }
                dragOffset = value.translation.width
            }
            .onEnded { _ in
                guard dragged == control, let from = shown.firstIndex(of: control) else { return }
                let target = Self.target(from: from, offset: dragOffset, count: shown.count)
                var transaction = Transaction()
                transaction.disablesAnimations = true
                withTransaction(transaction) {
                    dragged = nil
                    dragOffset = 0
                    if target != from { layout.move(control, toVisibleIndex: target) }
                }
            }
    }
}
