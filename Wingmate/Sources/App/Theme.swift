import AppKit
import SwiftUI

/// Wingmate's colours, corners and motion in one place (spec D-8).
enum Theme {
    /// The blue of buttons, selections and sent messages: the user's accent colour and the
    /// system colours (spec D-15b).
    static var blue: Color { .accentColor }
    static var nsBlue: NSColor { .controlAccentColor }
    static var green: Color { .green }
    /// The one fill of every green button (Start, Answer; Join is blue, spec K-27): a natural leaf green dark enough
    /// for white text on it (spec D-32).
    static let buttonGreen = Color(red: 0.2, green: 0.5, blue: 0.32)
    static var red: Color { .red }

    /// Fills on the dark notch: a control, a hovered or selected row.
    static var fill: Color { Color.white.level(0.1) }
    static var selectedFill: Color { Color.white.level(0.16) }

    enum Radius {
        static let small: CGFloat = 6
        static let medium: CGFloat = 8
        static let large: CGFloat = 12
    }
}

/// Three kinds of motion instead of a dozen timings (spec D-9).
/// The app's two tempos and the hover (spec D-19): every movement uses one of them.
enum Motion {
    /// Opening, closing and resizing the notch, and anything that moves as far.
    static var spring: Animation { AppleStyle.spring(response: 0.23, dampingFraction: 0.84) }
    /// The notch opening, also by a pinch: quicker than closing (spec N-34, N-37).
    static var open: Animation { AppleStyle.spring(response: 0.17, dampingFraction: 0.88) }
    /// Switching a tab, showing or hiding a small part: the system's snappy one (D-15g).
    static var quick: Animation {
        AppleStyle.reducesMotion ? .easeInOut(duration: 0.12) : .snappy(duration: 0.13)
    }
    /// Tiles sliding aside while one is dragged over them: a calm, soft spring (spec QT-18).
    static var reorder: Animation {
        AppleStyle.reducesMotion ? .easeInOut(duration: 0.2) : .spring(response: 0.42, dampingFraction: 0.86)
    }
    /// Hover highlights.
    static let hover = Animation.easeOut(duration: 0.12)
    /// A new tab's content fades in from the right, the same under every tab picker (spec D-29).
    static var tab: AnyTransition { .opacity.combined(with: .move(edge: .trailing)) }
}

extension View {
    /// The content under a tab picker: replaced on each tab change, fading in from the right like
    /// the Notifications' tabs, cut at its own edges while it moves (spec D-29, UM-8).
    func tabContent<Value: Hashable>(_ value: Value) -> some View {
        id(value)
            .transition(Motion.tab)
            .animation(Motion.quick, value: value)
            .clipped()
    }
}

/// The capsule-shaped segmented choice used across the notch (spec D-10): tabs, services,
/// clipboard lists. A lighter segment slides, like the system's segmented control on dark
/// (spec D-15e).
struct CapsulePicker<Item: Hashable>: View {
    let items: [Item]
    @Binding var selection: Item
    let title: (Item) -> String
    var badge: (Item) -> Int? = { _ in nil }
    @Namespace private var namespace
    @State private var hoverID = UUID()
    @State private var isHovered = false

    var body: some View {
        HStack(spacing: 2) {
            ForEach(items, id: \.self) { item in
                Button {
                    withAnimation(Motion.quick) { selection = item }
                } label: {
                    HStack(spacing: 4) {
                        Text(title(item))
                        if let count = badge(item), count > 0 {
                            Text("\(count)")
                                .font(.notch(size: 9, weight: .bold))
                                .numericTransition()
                                .foregroundStyle(.white)
                                .padding(.horizontal, 4)
                                .background(Capsule().fill(Color.red))
                        }
                    }
                    .font(.notch(size: 11, weight: item != selection ? .medium : .semibold))
                    .foregroundStyle(Color.white.opacity(item == selection ? 1 : 0.7))
                    .padding(.horizontal, 10)
                    .frame(height: 22)
                    .background {
                        if item == selection {
                            Capsule().fill(Color.white.opacity(0.24))
                                .shadow(color: .black.opacity(0.25), radius: 1.5, y: 0.5)
                                .matchedGeometryEffect(id: "selection", in: namespace)
                        }
                    }
                    .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(item == selection ? .isSelected : [])
            }
        }
        .padding(2)
        .background(Capsule().fill(Theme.fill))
        // Over the picker a swipe steps its tabs, in every module (spec S-6).
        .contentShape(Capsule())
        .onHover { inside in
            isHovered = inside
            if inside { HoveredTabs.shared.enter(hoverID, step: step) } else { HoveredTabs.shared.leave(hoverID) }
        }
        // A binding built from a captured value goes stale: hand over the current one after each
        // step, so the next swipe goes on from the tab now shown (spec S-7).
        .onChange(of: selection) { if isHovered { HoveredTabs.shared.enter(hoverID, step: step) } }
        .onChange(of: items) { if isHovered { HoveredTabs.shared.enter(hoverID, step: step) } }
        .onDisappear { isHovered = false; HoveredTabs.shared.leave(hoverID) }
    }

    /// The tab `offset` away, without wrapping around; false at either end.
    private func step(by offset: Int) -> Bool {
        guard let index = items.firstIndex(of: selection), items.indices.contains(index + offset) else { return false }
        selection = items[index + offset]
        return true
    }
}

/// An empty or failed state, the same everywhere (spec D-11): the system's own empty state
/// (spec D-15e) with a symbol, one sentence, and what to do about it.
struct EmptyStateView: View {
    let symbol: String
    let text: String
    var actionTitle: String?
    var action: () -> Void = {}

    /// Every module's empty state looks like the AI's "Ask … anything": a 26 pt symbol and
    /// 13 pt medium text, not the system's large bold title (spec D-20).
    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: symbol)
                .font(.notch(size: 26))
                .foregroundStyle(Color.white.level(0.45))
            Text(text)
                .font(.notch(size: 13, weight: .medium))
                .foregroundStyle(Color.white.level(0.6))
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            if let actionTitle { prominentButton(actionTitle).padding(.top, 4) }
        }
        .padding(.horizontal, 16)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    @ViewBuilder private func prominentButton(_ title: String) -> some View {
        if #available(macOS 26.0, *) {
            Button(title, action: action).buttonStyle(.glassProminent).controlSize(.small)
        } else {
            Button(title, action: action).buttonStyle(.borderedProminent).controlSize(.small)
        }
    }
}

/// A list row's filled box; with the design refinements on Black and Black over glass, a hairline
/// under it instead (spec D-47).
private struct RowBox: ViewModifier {
    let radius: CGFloat
    let level: Double
    @Environment(\.notchDesign) private var design
    @AppStorage(AppleStyle.refinedKey) private var refined = false

    func body(content: Content) -> some View {
        if refined, design == .black || design == .split {
            content.overlay(alignment: .bottom) { Rectangle().fill(Color.white.opacity(0.06)).frame(height: 0.5) }
        } else {
            content.background(RoundedRectangle(cornerRadius: radius, style: .continuous).fill(Color.white.level(level)))
        }
    }
}

extension View {
    func rowBox(radius: CGFloat, level: Double) -> some View {
        modifier(RowBox(radius: radius, level: level))
    }
}
