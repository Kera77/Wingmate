import AppKit
import SwiftUI

// MARK: - The modules in the middle of the pill (spec D-71…D-73, D-75)

/// Where the module icons stand: in the resting pill's middle, and in the open panel's top row.
enum PillModules {
    static let step: CGFloat = 28
    /// Between the thin lines at the ends and the icons.
    static let inset: CGFloat = 6
    /// Opening by hover, the pointer rests this long on an icon first, so others can be passed over.
    static let hoverDelay: TimeInterval = 0.3

    /// The icons' way to the top row. It ends exactly on time: a spring was still a few points away when
    /// the row's own icons took over, and they jumped (spec D-76).
    static let flight = Animation.timingCurve(0.3, 0, 0.1, 1, duration: 0.34)

    // The modules and the pill's ends trade places in the foreground (spec D-75).
    static let swap = Animation.easeOut(duration: 0.18)
    static let restingScale: CGFloat = 0.88
    static let endsScale: CGFloat = 0.9
    static var endsBrightness: Double { AppleStyle.increasesContrast ? 0.6 : 0.4 }

    /// An icon's white: faint at rest; pointed at, white, and the others fainter the further they stand.
    static func brightness(_ index: Int, pointed: Int?, contrast: Bool = AppleStyle.increasesContrast) -> Double {
        guard let pointed else { return contrast ? 0.6 : 0.35 }
        let level = switch abs(index - pointed) {
        case 0: 1.0
        case 1: 0.68
        case 2: 0.58
        default: 0.5
        }
        return contrast ? max(level, 0.6) : level
    }

    /// The middle of the pill: just as wide as the icons need; without them the notch it stands for.
    static func width(count: Int, notch: CGFloat) -> CGFloat {
        count == 0 ? notch : CGFloat(count) * step + 2 * inset
    }

    /// An icon's centre from the pill's middle.
    static func restingX(_ index: Int, count: Int) -> CGFloat {
        (CGFloat(index) - CGFloat(count - 1) / 2) * step
    }

    /// Its centre in the open panel's top row (`FeatureSwitcher`), from the panel's middle, where the row
    /// stands scrolled to the `selected` module. `side`: the row's width beside the notch.
    static func openX(_ index: Int, selected: Int?, count: Int, notch: CGFloat, side: CGFloat) -> CGFloat {
        let visible = FeatureSwitcher.visibleWidth(side: side)
        return -(notch / 2 + side) + FeatureSwitcher.leading + FeatureSwitcher.inset + FeatureSwitcher.itemWidth / 2
            + CGFloat(index) * FeatureSwitcher.step - FeatureSwitcher.scroll(to: selected, count: count, visible: visible)
    }

    /// The row has no room for it there: it fades out on its way.
    static func fits(_ openX: CGFloat, notch: CGFloat, side: CGFloat) -> Bool {
        let start = -(notch / 2 + side) + FeatureSwitcher.leading + FeatureSwitcher.inset
        return openX >= start && openX <= start + FeatureSwitcher.visibleWidth(side: side)
    }

    /// The icon nearest to a point `offset` right of the pill's middle.
    static func index(at offset: CGFloat, count: Int) -> Int? {
        guard count > 0 else { return nil }
        return min(max(Int((offset / step + CGFloat(count - 1) / 2).rounded()), 0), count - 1)
    }
}

extension NotchViewModel {
    /// The top row's modules, shown in this display's pill; none unless switched on (spec D-71). The Wings
    /// open on hover wherever the pointer is, so they leave the middle empty.
    var pillModules: [FeatureID] {
        guard DisplayLook.shared.pillModules, settings.externalStyle == .pill, !geometry.hasPhysicalNotch, !settings.hoverPreview
        else { return [] }
        return settings.listedFeatures
    }

    /// The middle of the closed notch's row: the notch, or the pill's modules.
    var rowSize: CGSize {
        CGSize(width: PillModules.width(count: pillModules.count, notch: geometry.notchSize.width), height: geometry.notchSize.height)
    }

    var rowRect: CGRect { geometry.rect(for: rowSize) }

    /// Opening: the top row's own icons come only once the pill's have flown there, as `PillLanding` tells
    /// (spec D-73, D-76).
    func flyPillModules(_ starts: Bool) {
        let flies = starts && !pillModules.isEmpty && !AppleStyle.reducesMotion
        if reveal.modulesFly != flies { reveal.modulesFly = flies }
    }
}

extension NotchController {
    /// The pointer opens this module: the pill's icon under it (spec D-72). Over a full-screen app none shows.
    var pointedPillModule: FeatureID? {
        let modules = model.pillModules
        let point = NSEvent.mouseLocation
        guard !model.isHiddenForFullScreen, notifications.peek == nil, hoverZone.contains(point),
              let index = PillModules.index(at: point.x - model.rowRect.midX, count: modules.count)
        else { return nil }
        return modules[index]
    }

    /// Lights the icon under the pointer and builds its module unseen (spec N-37); opening by hover, opens
    /// it once the pointer has rested there (spec D-72).
    func pointAtPillModule(opensOnHover: Bool) {
        let feature = pointedPillModule
        if model.pointedModule?.feature != feature {
            withAnimation(PillModules.swap) { model.pointedModule = feature.map { ($0, Date()) } }
        }
        guard let pointed = model.pointedModule else { return }
        let rested = Date().timeIntervalSince(pointed.since)
        // Not every icon passed over on the way.
        if rested >= 0.1 { model.prepareOpening(model.lastTab(of: pointed.feature)) }
        if opensOnHover, rested >= PillModules.hoverDelay { openPillModule(pointed.feature) }
    }

    func leavePillModules() {
        guard model.pointedModule != nil else { return }
        withAnimation(PillModules.swap) { model.pointedModule = nil }
    }

    func openPillModule(_ feature: FeatureID) {
        openBySwipe(into: model.lastTab(of: feature))
        withAnimation(Self.animation) { model.select(feature) }
        settings.lastFeature = model.currentFeature
    }
}

extension NotchView {
    /// The row is at rest: nothing else took the notch's place.
    private var showsPillModules: Bool {
        !model.isExpanded && hud.display == nil && calls.call == nil && devices.current == nil && wingsPeek == nil
            && !showsScreenshotPeek
    }

    @ViewBuilder var pillModules: some View {
        if layer == .content, !model.pillModules.isEmpty {
            let layout = indicatorLayout
            PillModulesRow(
                model: model, isShown: showsPillModules, side: anchoredSideWidth, trim: pillTrim,
                lines: (layout.hasLeftLine, layout.rightWidth > 0 && !layout.folds.right), open: openModule
            )
        }
    }
}

/// The modules' icons between two thin lines. They stay one view while the notch opens, so each one flies
/// from the pill to its place in the top row, whose own icons take over there (spec D-71, D-73).
private struct PillModulesRow: View {
    var model: NotchViewModel
    let isShown: Bool
    let side: CGFloat
    let trim: CGFloat
    /// What stands beside the pill on the left and on the right is cut off by a line.
    let lines: (left: Bool, right: Bool)
    let open: (FeatureID) -> Void
    @Environment(\.displayScale) private var displayScale

    var body: some View {
        let modules = model.pillModules
        let isOpen = model.isExpanded
        let notch = model.geometry.notchSize.width
        let pointed = modules.firstIndex { $0 == model.pointedModule?.feature }
        let current = isOpen ? modules.firstIndex(of: model.settings.hostFeature(of: model.currentFeature)) : nil
        let scale = isOpen || pointed != nil || AppleStyle.reducesMotion ? 1 : PillModules.restingScale
        ZStack {
            line(isOn: lines.left).offset(x: -model.rowSize.width / 2)
            line(isOn: lines.right).offset(x: model.rowSize.width / 2)
            ForEach(Array(modules.enumerated()), id: \.element) { index, feature in
                let openX = PillModules.openX(index, selected: current, count: modules.count, notch: notch, side: side)
                let isGone = isOpen && !PillModules.fits(openX, notch: notch, side: side)
                icon(feature, color: index == current ? .white : isOpen ? .white.level(0.7)
                    : .white.opacity(PillModules.brightness(index, pointed: pointed)))
                    .opacity(isGone ? 0 : 1)
                    .environment(\.displayScale, displayScale * scale) // Drawn at its shown size, sharp on 1× (D-40).
                    .scaleEffect(scale)
                    // Both ends are whole points; not rounded on the way, where it stuttered (spec D-76).
                    .offset(x: isOpen ? openX : PillModules.restingX(index, count: modules.count))
                    // Slower than the notch, so they are seen swimming out; back with it, inside its edge.
                    .animation(isOpen ? PillModules.flight : Motion.spring, value: isOpen)
            }
            Color.clear
                .modifier(PillLanding(progress: isOpen ? 1 : 0) { if model.reveal.modulesFly { model.reveal.modulesFly = false } })
                .animation(isOpen ? PillModules.flight : nil, value: isOpen)
                .allowsHitTesting(false)
        }
        .frame(width: model.rowSize.width, height: isOpen ? model.geometry.menuBarHeight : model.rowSize.height)
        .offset(y: -trim / 2)
        .allowsHitTesting(isShown)
        .accessibilityHidden(!isShown)
    }

    private func icon(_ feature: FeatureID, color: Color) -> some View {
        Image(symbol: feature.symbolName)
            .font(.notch(size: 12, weight: .semibold))
            .foregroundStyle(color)
            .frame(width: PillModules.step, height: 20)
            .contentShape(Rectangle())
            .onTapGesture { open(feature) }
            .accessibilityLabel(feature.title)
            .accessibilityAddTraits(.isButton)
            .accessibilityIdentifier("pill." + feature.rawValue)
            .opacity(isShown || model.reveal.modulesFly ? 1 : 0)
            // Arrived, the top row's own icon takes over in the same frame (spec D-76).
            .animation(model.isExpanded ? nil : .easeOut(duration: 0.12), value: isShown || model.reveal.modulesFly)
    }

    private func line(isOn: Bool) -> some View {
        Rectangle().fill(Color.white.level(0.22)).frame(width: 1, height: 12).opacity(isOn && isShown ? 1 : 0)
    }
}

/// Tells when the flying icons have arrived, in their own animation (spec D-76).
private struct PillLanding: ViewModifier, Animatable {
    var progress: CGFloat
    let landed: @MainActor () -> Void

    nonisolated var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }

    func body(content: Content) -> some View {
        content.onChange(of: progress >= 1) { _, hasLanded in if hasLanded { landed() } }
    }
}

extension View {
    /// One end of the pill while the pointer is on its modules: fainter and a little smaller (spec D-75).
    func steppedBack(_ isBack: Bool, towards middle: UnitPoint) -> some View {
        opacity(isBack ? PillModules.endsBrightness : 1)
            .scaleEffect(isBack && !AppleStyle.reducesMotion ? PillModules.endsScale : 1, anchor: middle)
    }
}
