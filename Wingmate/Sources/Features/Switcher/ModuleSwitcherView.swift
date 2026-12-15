import SwiftUI

/// The chosen modules in one row under the notch (spec QS-4, QS-12), like the switcher's App Icons.
struct ModuleSwitcherView: View {
    var switcher: ModuleSwitcher
    let notchHeight: CGFloat
    let width: CGFloat

    /// Smaller tiles rather than a second row (spec QS-12).
    private var scale: CGFloat {
        ModuleSwitcher.rowScale(count: switcher.items.count, scale: switcher.settings.size.scale, width: width)
    }
    /// The highlight slides from one module to the next (spec AS-5b).
    @Namespace private var highlight

    var body: some View {
        let tile = SwitcherLayout.tile(.icons, scale: scale)
        VStack(spacing: 0) {
            Color.clear.frame(height: notchHeight)
            HStack(spacing: SwitcherLayout.spacing) {
                ForEach(Array(switcher.items.enumerated()), id: \.element) { index, feature in
                    entry(feature, isSelected: index == switcher.selection)
                        .growing(index == switcher.selection, tile: tile)
                        .frame(width: tile.width, height: tile.height)
                        .contentShape(Rectangle())
                        .onHover { if $0 { switcher.choose(index) } }
                        .onTapGesture { switcher.pick(index) }
                }
            }
            .padding(SwitcherLayout.padding)
            .animation(Motion.quick, value: switcher.selection)
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func entry(_ feature: FeatureID, isSelected: Bool) -> some View {
        let shape = RoundedRectangle(cornerRadius: AppleStyle.corner(12) * scale, style: .continuous)
        let side = SwitcherLayout.grown((60 * scale).whole, isSelected)
        let growth = SwitcherLayout.textGrowth(isSelected)
        return VStack(spacing: 4) {
            Image(symbol: feature.symbolName)
                .font(.system(size: 26 * scale * growth, weight: .medium))
                .foregroundStyle(.white)
                .frame(width: side, height: side)
                .background(Circle().fill(Color.white.level(0.1)))
            Text(feature.title)
                .font(.notch(size: 10 * growth, weight: .medium))
                .foregroundStyle(.white)
                .lineLimit(1)
        }
        .padding(6)
        .background {
            if isSelected {
                shape.fill(Color.white.level(0.18))
                    .overlay(shape.strokeBorder(Theme.blue, lineWidth: 2))
                    .matchedGeometryEffect(id: "selection", in: highlight)
            }
        }
    }
}

/// The module row, built ahead and unseen like the window switcher's list (spec AS-30, QS-21).
struct ModuleSwitcherPage: View {
    var switcher: ModuleSwitcher
    var model: NotchViewModel

    var body: some View {
        let isShown = model.showsModuleSwitcher && !model.showsTour && model.whatsNew.isEmpty && model.editor == nil
        if switcher.settings.moduleSwitcherOn || isShown {
            let width = isShown ? model.openSize.width : model.geometry.windowSize.width
            ModuleSwitcherView(switcher: switcher, notchHeight: model.geometry.notchSize.height, width: width)
                .frame(width: width, height: isShown ? model.openSize.height : 0)
                .opacity(isShown ? 1 : 0)
                .allowsHitTesting(isShown)
                .accessibilityHidden(!isShown)
                // Unseen it takes no room, so the closed notch's own row stays where it is.
                .frame(width: isShown ? nil : 0, height: isShown ? nil : 0, alignment: .top)
        }
    }
}

extension NotchView {
    /// The window switcher's list and the module row, built ahead and unseen (spec AS-30, QS-21).
    @ViewBuilder var switcherPages: some View {
        if let switcher {
            SwitcherPage(switcher: switcher, model: model)
            ModuleSwitcherPage(switcher: switcher.modules, model: model)
        }
    }
}
