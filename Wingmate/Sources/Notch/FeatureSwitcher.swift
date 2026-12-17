import SwiftUI

/// Capsule-shaped icon switcher in the panel's top row (spec M-1). Holding Command while
/// dragging an icon reorders the features (spec M-6). During the drag the views keep their
/// order and only move by offsets, so the gesture is never interrupted; the order changes when
/// the icon is dropped.
struct FeatureSwitcher: View {
    let features: [FeatureID]
    let selected: FeatureID?
    /// The row's width beside the notch.
    let side: CGFloat
    let isOpen: Bool
    /// The pill's icons are on their way: they get the capsules once they are here (spec D-76).
    let waitsForIcons: Bool
    let select: (FeatureID) -> Void
    let move: (FeatureID, Int) -> Void

    static let itemWidth: CGFloat = 32
    static let spacing: CGFloat = 2
    static var step: CGFloat { itemWidth + spacing }
    /// The capsule's inset around the icons, and its margin at the panel's edge.
    static let inset: CGFloat = 3
    static let leading: CGFloat = 14
    private static let coordinateSpace = "FeatureSwitcher"

    @State private var dragged: FeatureID?
    @State private var dragOffset: CGFloat = 0
    /// The icon under the pointer: the same grey highlight as the buttons right of the notch (spec M-25, M-26).
    @State private var hovered: FeatureID?

    /// The features shown, with their index in `features`.
    private var shown: [(index: Int, feature: FeatureID)] {
        features.enumerated().map { ($0.offset, $0.element) }
    }

    static func targetIndex(from: Int, offset: CGFloat, count: Int) -> Int {
        min(max(from + Int((offset / step).rounded()), 0), max(count - 1, 0))
    }

    /// How far an icon is shifted while another one is dragged over its place.
    static func shift(of index: Int, draggedFrom from: Int, to target: Int) -> CGFloat {
        if target > from, index > from, index <= target { return -step }
        if target < from, index >= target, index < from { return step }
        return 0
    }

    /// Where the dragged icon would land.
    private var target: Int? {
        guard let dragged, let from = shown.firstIndex(where: { $0.feature == dragged }) else { return nil }
        return Self.targetIndex(from: from, offset: dragOffset, count: shown.count)
    }

    static func visibleWidth(side: CGFloat) -> CGFloat { side - leading - 2 * inset }

    /// How far a freshly opened row is scrolled: just enough to show the selected icon.
    static func scroll(to selected: Int?, count: Int, visible: CGFloat) -> CGFloat {
        guard let selected else { return 0 }
        let hidden = CGFloat(count) * step - spacing - visible
        return max(0, min(hidden, CGFloat(selected) * step + itemWidth - visible))
    }

    var body: some View {
        // Too many icons beside the notch: the row scrolls with a two-finger swipe, like the
        // buttons on the right; the swipe never switches modules (spec M-24).
        ViewThatFits(in: .horizontal) {
            row
            ScrollViewReader { proxy in
                ScrollView(.horizontal, showsIndicators: false) {
                    row
                }
                .onAppear { reveal(selected, with: proxy, animated: false) }
                .onChange(of: selected) { _, feature in reveal(feature, with: proxy, animated: true) }
                .mask(
                    LinearGradient(stops: [.init(color: .black, location: 0.88), .init(color: .clear, location: 1)],
                                   startPoint: .leading, endPoint: .trailing)
                )
            }
        }
        .padding(Self.inset)
        .background(Capsule(style: .continuous).fill(Color.white.level(0.1)).modifier(comesAfterIcons))
    }

    /// The capsules fade in around the icons once they have arrived; gone at once when a flight starts.
    private var comesAfterIcons: some ViewModifier { FadesIn(isOn: !waitsForIcons) }

    private var row: some View {
        HStack(spacing: Self.spacing) {
            ForEach(shown, id: \.feature) { index, feature in
                icon(feature)
                    .sharpOffset(x: offset(of: index, feature: feature))
                    .zIndex(feature == dragged ? 1 : 0)
                    .onTapGesture { select(feature) }
                    .gesture(reorderGesture(for: feature))
                    // No tooltip with the name on hover (spec M-22).
                    .accessibilityLabel(feature.title)
                    .accessibilityAddTraits(.isButton).accessibilityIdentifier("strip." + feature.rawValue)
                    .id(feature)
            }
        }
        .coordinateSpace(name: Self.coordinateSpace)
    }

    /// The current module's icon is scrolled into view (spec M-9).
    private func reveal(_ feature: FeatureID?, with proxy: ScrollViewProxy, animated: Bool) {
        guard let feature, dragged == nil else { return }
        // Opening, always scrolled the same for a module, where the pill's icons fly to (spec D-76).
        if !isOpen || waitsForIcons {
            let visible = Self.visibleWidth(side: side)
            guard let index = features.firstIndex(of: feature), visible > Self.itemWidth else { return }
            let x = CGFloat(index) * Self.step - Self.scroll(to: index, count: features.count, visible: visible)
            return proxy.scrollTo(feature, anchor: UnitPoint(x: x / (visible - Self.itemWidth), y: 0.5))
        }
        withAnimation(animated && !AppleStyle.reducesMotion ? Motion.quick : nil) { proxy.scrollTo(feature) }
    }

    private func offset(of index: Int, feature: FeatureID) -> CGFloat {
        if feature == dragged { return dragOffset }
        guard let dragged, let from = shown.firstIndex(where: { $0.feature == dragged }), let target else { return 0 }
        return Self.shift(of: index, draggedFrom: from, to: target)
    }

    private func icon(_ feature: FeatureID) -> some View {
        let isSelected = feature == selected
        let isDragged = feature == dragged
        let color = isSelected || isDragged ? Color.white : Color.white.level(0.7)
        return Image(symbol: feature.symbolName)
            .font(.notch(size: 12, weight: .semibold))
            .frame(width: Self.itemWidth, height: 22)
            .foregroundStyle(color)
            .opacity(waitsForIcons ? 0 : 1)
            .animation(nil, value: waitsForIcons)
            // Hover is the selected capsule's shape in the old grey, never wider than the icon,
            // so it does not touch the selected one beside it (spec M-26).
            .background(
                Capsule(style: .continuous)
                    .fill(capsuleFill(isSelected: isSelected, isDragged: isDragged, isHovered: hovered == feature))
                    .modifier(comesAfterIcons)
            )
            .scaleEffect(isDragged ? 1.12 : 1)
            .contentShape(Rectangle())
            .onHover { inside in
                if inside { hovered = feature } else if hovered == feature { hovered = nil }
            }
            .animation(Motion.hover, value: hovered)
            .animation(Motion.quick, value: target)
    }

    private func capsuleFill(isSelected: Bool, isDragged: Bool, isHovered: Bool) -> Color {
        if isDragged { return Color.white.level(0.32) }
        if isSelected { return Color.white.level(0.22) }
        return Color.white.opacity(isHovered && dragged == nil ? 0.08 : 0)
    }

    private func reorderGesture(for feature: FeatureID) -> some Gesture {
        // Measured in the row's space: the dragged icon moving does not change the translation.
        DragGesture(minimumDistance: 3, coordinateSpace: .named(Self.coordinateSpace))
            .onChanged { value in
                if dragged == nil {
                    // Only a drag started with Command held reorders.
                    guard NSEvent.modifierFlags.contains(.command) else { return }
                    dragged = feature
                }
                guard dragged == feature else { return }
                dragOffset = value.translation.width
            }
            .onEnded { _ in
                guard dragged == feature, let from = shown.firstIndex(where: { $0.feature == feature }) else { return }
                let target = Self.targetIndex(from: from, offset: dragOffset, count: shown.count)
                var transaction = Transaction()
                transaction.disablesAnimations = true
                withTransaction(transaction) {
                    dragged = nil
                    dragOffset = 0
                    if target != from { move(feature, target) }
                }
            }
    }
}

private struct FadesIn: ViewModifier {
    let isOn: Bool

    func body(content: Content) -> some View {
        content.opacity(isOn ? 1 : 0).animation(isOn ? .easeOut(duration: 0.18) : nil, value: isOn)
    }
}
