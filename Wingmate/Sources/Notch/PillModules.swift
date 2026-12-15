import AppKit
import SwiftUI

// MARK: - The modules in the middle of the pill (spec D-71…D-73)

/// Where the module icons stand: in the resting pill's middle, and in the open panel's top row.
enum PillModules {
    static let step: CGFloat = 28
    /// Between the thin lines at the ends and the icons.
    static let inset: CGFloat = 6
    /// Opening by hover, the pointer rests this long on an icon first, so others can be passed over.
    static let hoverDelay: TimeInterval = 0.3

    /// The icons' way to the top row.
    static let flight: TimeInterval = 0.34

    /// The middle of the pill: just as wide as the icons need; without them the notch it stands for.
    static func width(count: Int, notch: CGFloat) -> CGFloat {
        count == 0 ? notch : CGFloat(count) * step + 2 * inset
    }

    /// An icon's centre from the pill's middle.
    static func restingX(_ index: Int, count: Int) -> CGFloat {
        (CGFloat(index) - CGFloat(count - 1) / 2) * step
    }

    /// Its centre in the open panel's top row (`FeatureSwitcher`), from the panel's middle; the ones that
    /// do not fit there go to the row's end. `side`: the row's width beside the notch.
    static func openX(_ index: Int, notch: CGFloat, side: CGFloat) -> CGFloat {
        let start = -(notch / 2 + side) + 14 + 3 + FeatureSwitcher.itemWidth / 2
        return min(start + CGFloat(index) * FeatureSwitcher.step, -notch / 2 - FeatureSwitcher.itemWidth / 2)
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

    /// Opening: the top row's own icons come only once the pill's have flown there (spec D-73).
    func flyPillModules(_ starts: Bool) {
        let flies = starts && !pillModules.isEmpty && !AppleStyle.reducesMotion
        if reveal.modulesFly != flies { reveal.modulesFly = flies }
        guard flies else { return }
        let opening = UUID()
        reveal.flight = opening
        Task {
            try? await Task.sleep(for: .seconds(PillModules.flight))
            if reveal.flight == opening { reveal.modulesFly = false }
        }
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
            withAnimation(Motion.hover) { model.pointedModule = feature.map { ($0, Date()) } }
        }
        guard let pointed = model.pointedModule else { return }
        let rested = Date().timeIntervalSince(pointed.since)
        // Not every icon passed over on the way.
        if rested >= 0.1 { model.prepareOpening(model.lastTab(of: pointed.feature)) }
        if opensOnHover, rested >= PillModules.hoverDelay { openPillModule(pointed.feature) }
    }

    func leavePillModules() {
        guard model.pointedModule != nil else { return }
        withAnimation(Motion.hover) { model.pointedModule = nil }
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
                lines: (layout.leftWidth > 0 && !layout.folds.left, layout.rightWidth > 0 && !layout.folds.right), open: openModule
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

    var body: some View {
        let modules = model.pillModules
        let isOpen = model.isExpanded
        let notch = model.geometry.notchSize.width
        ZStack {
            line(isOn: lines.left).offset(x: -model.rowSize.width / 2)
            line(isOn: lines.right).offset(x: model.rowSize.width / 2)
            ForEach(Array(modules.enumerated()), id: \.element) { index, feature in
                icon(feature, isCurrent: isOpen && feature == model.settings.hostFeature(of: model.currentFeature))
                    .sharpOffset(
                        x: isOpen ? PillModules.openX(index, notch: notch, side: side) : PillModules.restingX(index, count: modules.count)
                    )
                    // Slower than the notch, so they are seen swimming out; back with it, inside its edge.
                    .animation(isOpen ? .smooth(duration: PillModules.flight) : Motion.spring, value: isOpen)
            }
        }
        .frame(width: model.rowSize.width, height: isOpen ? model.geometry.menuBarHeight : model.rowSize.height)
        .offset(y: -trim / 2)
        .allowsHitTesting(isShown)
        .accessibilityHidden(!isShown)
    }

    private func icon(_ feature: FeatureID, isCurrent: Bool) -> some View {
        let isPointed = model.pointedModule?.feature == feature
        return Image(symbol: feature.symbolName)
            .font(.notch(size: 12, weight: .semibold))
            .foregroundStyle(isPointed || isCurrent ? Color.white : Color.white.level(0.7))
            .frame(width: PillModules.step, height: 20)
            .background(Capsule(style: .continuous).fill(Color.white.opacity(isPointed && isShown ? 0.16 : 0)))
            .contentShape(Rectangle())
            .onTapGesture { open(feature) }
            .accessibilityLabel(feature.title)
            .accessibilityAddTraits(.isButton)
            .accessibilityIdentifier("pill." + feature.rawValue)
            .opacity(isShown || model.reveal.modulesFly ? 1 : 0)
            // Arrived, it goes once the top row's own icon has come in under it (spec D-73).
            .animation(model.isExpanded ? .linear(duration: 0.05).delay(0.1) : .easeOut(duration: 0.12),
                       value: isShown || model.reveal.modulesFly)
    }

    private func line(isOn: Bool) -> some View {
        Rectangle().fill(Color.white.level(0.22)).frame(width: 1, height: 12).opacity(isOn && isShown ? 1 : 0)
    }
}
