import AppKit
import SwiftUI

// MARK: - The swipe's direction picks the module (spec N-47…N-50)

extension NotchController {
    /// The slots with a module, down always (it opens the previous one).
    var dialSlots: [SwipeDial.Slot] {
        let modules = GestureSettings.shared.dialModules
        return SwipeDial.Slot.allCases.filter { $0 == .down || modules[$0].map(settings.isEnabled) == true }
    }

    func handleDialSwipe(_ event: NSEvent) -> Bool {
        let inverted = event.isDirectionInvertedFromDevice
        let began: Bool? = event.phase.isEmpty && event.momentumPhase.isEmpty ? nil : event.phase.contains(.began)
        let slots = dialSlots
        let move = SwipeDial.Move(
            right: inverted ? event.scrollingDeltaX : -event.scrollingDeltaX,
            down: inverted ? event.scrollingDeltaY : -event.scrollingDeltaY,
            began: began, ended: event.phase.contains(.ended) || event.phase.contains(.cancelled),
            isMomentum: !event.momentumPhase.isEmpty, time: event.timestamp
        )
        let step = model.reveal.dial.handle(move, has: slots.contains)
        switch step {
        // Gone at once, so a quick next swipe never shows the old side fading (spec N-50, N-53).
        case .cancel: hideDial(animated: false)
        case .open(let slot): openFromDial(slot)
        case .aim, nil: followDial(step)
        }
        // The whole trackpad gesture is the dial's, from its first event.
        return step != nil || began != nil
    }

    /// The locked direction's icons and the pick among them (spec N-48, N-50).
    private func followDial(_ step: SwipeDial.Step?) {
        var aim = model.reveal.dialAim
        if case .aim(let slot) = step { aim = slot }
        // In the wide middle no side shows its icons (spec N-54); a finished swipe's leftover events,
        // such as the swipe up that closed the module it opened, bring none back (spec N-58).
        let dial = model.reveal.dial
        let direction = dial.centred || dial.done ? nil : dial.direction
        guard aim != model.reveal.dialAim || direction != model.reveal.dialDirection else { return }
        // A new side swaps its icons at once; only the pick within a side grows smoothly (spec N-53).
        var transaction = Transaction(animation: direction == model.reveal.dialDirection ? NotchView.quickAnimation : nil)
        transaction.disablesAnimations = direction != model.reveal.dialDirection
        withTransaction(transaction) { (model.reveal.dialAim, model.reveal.dialDirection) = (aim, direction) }
    }

    /// The icons go at once and the module opens (spec N-50).
    private func openFromDial(_ slot: SwipeDial.Slot) {
        hideDial(animated: false)
        if slot == .down { openDown() } else { openBySwipe(into: GestureSettings.shared.dialModules[slot]) }
    }

    func hideDial(animated: Bool = true) {
        guard model.reveal.dialAim != nil || model.reveal.dialDirection != nil else { return }
        var transaction = Transaction(animation: animated ? NotchView.quickAnimation : nil)
        transaction.disablesAnimations = !animated
        withTransaction(transaction) {
            model.reveal.dialAim = nil
            model.reveal.dialDirection = nil
        }
    }
}

/// The locked direction's icons by the closed notch: two right beside it on a side, one on its bottom
/// edge near the corner on a diagonal, none down; the picked one grows, none when pulled back (spec N-48, N-50).
struct SwipeDialView: View {
    let modules: [(slot: SwipeDial.Slot, feature: FeatureID)]
    let aim: SwipeDial.Slot?
    /// The closed notch's size.
    let notch: CGSize
    /// The physical notch's middle from the dial's, which follows the black area (spec N-57).
    var middle: CGFloat = 0

    private static let icon: CGFloat = 24
    private static let gap: CGFloat = 6

    var body: some View {
        ZStack(alignment: .top) {
            ForEach(modules, id: \.slot) { slot, feature in
                let isAim = aim == slot
                let center = position(of: slot)
                Image(symbol: feature.symbolName)
                    .font(.notch(size: 11, weight: .semibold))
                    // No backdrop: grey, white once picked (spec N-50).
                    .foregroundStyle(isAim ? Color.white : Color.gray)
                    .frame(width: Self.icon, height: Self.icon)
                    .scaleEffect(isAim ? 1.2 : 1)
                    .sharpOffset(x: center.x, y: center.y - Self.icon / 2)
                    .accessibilityLabel(feature.title)
            }
        }
        .frame(width: notch.width + 6 * (Self.icon + 2 * Self.gap), height: notch.height + 2 * Self.icon, alignment: .top)
        .allowsHitTesting(false)
    }

    /// The icon's middle, from the closed notch's top middle.
    private func position(of slot: SwipeDial.Slot) -> CGPoint {
        let side = notch.width / 2 + Self.gap + Self.icon / 2
        // On the bottom edge, a little in from the corner (spec N-50).
        let corner = CGPoint(x: notch.width / 2 - Self.icon / 2 - 14, y: notch.height + Self.icon / 2 + 4)
        switch slot {
        case .leftShort: return CGPoint(x: -side, y: notch.height / 2)
        case .leftLong: return CGPoint(x: -(side + Self.icon + Self.gap), y: notch.height / 2)
        case .leftFar: return CGPoint(x: -(side + 2 * (Self.icon + Self.gap)), y: notch.height / 2)
        case .rightFar: return CGPoint(x: side + 2 * (Self.icon + Self.gap), y: notch.height / 2)
        case .rightShort: return CGPoint(x: side, y: notch.height / 2)
        case .rightLong: return CGPoint(x: side + Self.icon + Self.gap, y: notch.height / 2)
        case .downLeft: return CGPoint(x: -corner.x, y: corner.y)
        case .downRight: return corner
        case .downLong: return CGPoint(x: middle, y: notch.height + Self.icon / 2 + 4)
        case .down: return .zero // Never shown.
        }
    }
}

extension NotchView {
    @ViewBuilder var swipeDial: some View {
        // One module in the direction opens at once, without icons (spec N-56).
        if layer == .content, let direction = model.reveal.dialDirection, showsDial(toward: direction) {
            let notch = CGSize(width: capsule.width, height: size.height - pillTrim)
            let shift = collapsedOffset + capsule.shift
            SwipeDialView(modules: dialModules(toward: direction), aim: model.reveal.dialAim, notch: notch, middle: -shift)
                .sharpOffset(x: shift)
                .padding(.top, isPill ? geometry.pillGap : 0)
                .transition(.opacity)
        }
    }
    /// More than one module that way (down always counts its own, the previous one).
    func showsDial(toward direction: SwipeDial.Direction) -> Bool {
        // Down shows its long module's icon only once the swipe is long (spec N-57).
        if direction == .down { return model.reveal.dialAim == .downLong }
        return dialModules(toward: direction).count > 1
    }

    /// The icons of the direction the swipe is locked to (spec N-50).
    func dialModules(toward direction: SwipeDial.Direction) -> [(slot: SwipeDial.Slot, feature: FeatureID)] {
        let modules = GestureSettings.shared.dialModules
        return SwipeDial.Slot.allCases.compactMap { slot in
            guard slot.direction == direction, let feature = modules[slot], settings.isEnabled(feature) else { return nil }
            return (slot, feature)
        }
    }
}
