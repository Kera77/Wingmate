import AppKit
import SwiftUI

/// Which sides of the closed notch are folded to a short white line, because their content
/// would cover the menu bar even with the badges behind the "+" (spec B-18).
struct SideFolds: Equatable {
    var left = false
    var right = false

    static let none = SideFolds()

    /// `layout`: the row as it would be shown; `leftRoom` / `rightRoom`: room before the menu
    /// bar's items on each side (nil: no limit). An unfolded side is never folded.
    static func make(
        layout: IndicatorLayout, leftRoom: CGFloat?, rightRoom: CGFloat?, leftUnfolded: Bool, rightUnfolded: Bool
    ) -> SideFolds {
        let left = layout.unfoldedLeftWidth
        let right = layout.unfoldedRightWidth
        return SideFolds(
            left: !leftUnfolded && left > 0 && leftRoom.map { left > $0 } == true,
            right: !rightUnfolded && right > 0 && rightRoom.map { right > $0 } == true
        )
    }
}

extension IndicatorLayout {
    /// Outside the leftmost item.
    var startPadding: CGFloat { musicSlot == nil ? Self.padding : musicGap }

    /// From the row's left end to the "+" or the first badge, after the music (spec MU-22).
    private var badgesStart: CGFloat {
        startPadding + (musicSlot == nil ? 0 : Self.ringSlotWidth + Self.badgeSpacing)
    }

    /// Badges or icons stand beside the pill's modules; the music alone needs no line (spec D-71, MU-22).
    var hasLeftLine: Bool { !folds.left && (!badgeWidths.isEmpty || overflowWidth > 0 || !iconSlots.isEmpty) }

    /// The music's hover zone, from the row's left end to halfway to its neighbour (spec MU-22).
    func musicRange(notchRect: CGRect) -> ClosedRange<CGFloat>? {
        guard musicSlot != nil, !folds.left else { return nil }
        let start = notchRect.minX - leftWidth
        return start...(start + (startPadding + Self.ringSlotWidth + Self.badgeSpacing / 2) * scale)
    }

    /// Horizontal extent of app badge `index` (0 = leftmost).
    func badgeRange(_ index: Int, notchRect: CGRect) -> ClosedRange<CGFloat> {
        let before = badgeWidths.prefix(index).reduce(0, +) + CGFloat(index) * Self.badgeSpacing
        let start = notchRect.minX - leftWidth + (badgesStart + overflowSpan + before) * scale
        return start...(start + badgeWidths[index] * scale)
    }

    /// The app badge under a point (global coordinates), if any.
    func badge(at point: CGPoint, notchRect: CGRect) -> Int? {
        guard !folds.left, point.y >= notchRect.minY, point.y <= notchRect.maxY + NotchGeometry.topEdgeTolerance else {
            return nil
        }
        let margin = Self.badgeSpacing / 2 * scale
        return badgeWidths.indices.first {
            let range = badgeRange($0, notchRect: notchRect)
            return point.x >= range.lowerBound - margin && point.x <= range.upperBound + margin
        }
    }

    /// Horizontal extent of the "+", if there is one.
    func overflowRange(notchRect: CGRect) -> ClosedRange<CGFloat>? {
        guard overflowWidth > 0, !folds.left else { return nil }
        let start = notchRect.minX - leftWidth + badgesStart * scale
        return start...(start + overflowWidth * scale)
    }

    /// Everything left of the notch (badges, "+", icons), for hover.
    func leftRange(notchRect: CGRect) -> ClosedRange<CGFloat>? {
        guard leftWidth > 0 else { return nil }
        return (notchRect.minX - leftWidth)...notchRect.minX
    }
}

/// A side that would cover the menu bar: a short white line says more opens on hover (spec B-18).
struct FoldHint: View {
    var body: some View {
        Capsule(style: .continuous)
            .fill(Color.white.level(0.85))
            .frame(width: 3, height: 14)
            .padding(.horizontal, 2)
            .help("Hover to show more")
    }
}

/// "‹ +3": more badges than fit beside the menu bar; hovering shows them (spec B-8).
struct OverflowChip: View {
    let count: Int
    var symbol = "chevron.left"
    var help: String?

    var body: some View {
        HStack(spacing: 2) {
            Image(systemName: symbol)
                .font(.notch(size: 8, weight: .bold))
            Text("+\(count)").numericTransition()
                .font(.notch(size: 11, weight: .semibold, design: .rounded))
                .monospacedDigit()
        }
        .foregroundStyle(Color.white.level(0.85))
        .frame(width: IndicatorLayout.overflowChipWidth, height: IndicatorLayout.capsuleHeight)
        .background(Capsule(style: .continuous).fill(Color.white.level(0.14)))
        .frame(height: IndicatorLayout.iconHeight)
        .help(help ?? "\(count) more app\(count == 1 ? "" : "s") with notifications")
    }
}

extension IndicatorItem {
    /// Its right end is a half circle, which a round notch end can follow (spec CL-59, K-42, CL-60). An
    /// unfolded meeting or usage ends with its X.
    var endsRound: Bool {
        switch self {
        case .sessions, .meeting(_, unfolded: false), .usage(_, unfolded: false): true
        default: false
        }
    }
}

extension NotchViewModel {
    func setRightRoom(_ room: CGFloat?) {
        if let room, let current = rightRoom, abs(room - current) < 2 { return }
        if room != rightRoom { rightRoom = room }
    }

    func setRightUnfolded(_ unfolded: Bool) {
        if unfolded != rightUnfolded { rightUnfolded = unfolded }
    }

    /// The closed notch's row with the badges that fit, each side folded to a white line if it
    /// would still cover the menu bar (spec B-8, B-18).
    func foldedLayout(items: [IndicatorItem], fit: BadgeFit) -> IndicatorLayout {
        var layout = IndicatorLayout(items: items, badges: fit.shown, overflow: fit.hidden > 0, hidesIcons: fit.hidesIcons)
        layout.endPadding = endPadding(items: items)
        layout.musicGap = roundEndGap
        layout.scale = geometry.indicatorScale
        layout.folds = SideFolds.make(
            layout: layout, leftRoom: badgeRoom, rightRoom: rightRoom, leftUnfolded: badgesUnfolded,
            rightUnfolded: rightUnfolded || items.contains { if case .sessions(_, true, _, _, _) = $0 { true } else { false } }
        )
        return layout
    }

    /// A rounded notch's or a pill's end hugs the sessions' half circle (spec CL-59) or a meeting's
    /// countdown (spec K-42), both round ends; otherwise the usual margin.
    func endPadding(items: [IndicatorItem]) -> CGFloat {
        items.last { $0.slotWidth > 0 }?.endsRound == true ? roundEndGap : IndicatorLayout.padding
    }

    /// The gap between a round notch end and a round item in it, as above and below it; the usual
    /// margin at a square end (spec CL-59, MU-22).
    var roundEndGap: CGFloat {
        let isPill = settings.externalStyle == .pill && !geometry.hasPhysicalNotch
        guard settings.roundedNotch || isPill else { return IndicatorLayout.padding }
        let row = geometry.notchSize.height / geometry.indicatorScale - (isPill ? 2 * NotchView.pillGap : 0)
        return max(((row - NotchView.ringDiameter(isPill: isPill, notchHeight: geometry.notchSize.height)) / 2).rounded(), 1)
    }
}

// MARK: - Menu bar room (spec B-8)

extension NotchController {
    /// How much room the menu bar leaves left of this display's notch.
    func applyMenuBar(_ snapshot: MenuBarSnapshot) {
        let screens = NSScreen.screens.map(\.frame)
        let primaryMaxY = NSScreen.screens.first?.frame.maxY ?? model.geometry.screenFrame.maxY
        let notch = model.rowRect
        let edge = MenuBarSpace.occupiedEdge(
            on: model.geometry.screenFrame, screens: screens, primaryMaxY: primaryMaxY, notchMinX: notch.minX, snapshot: snapshot
        )
        let rightEdge = MenuBarSpace.occupiedRightEdge(
            on: model.geometry.screenFrame, screens: screens, primaryMaxY: primaryMaxY, notchMaxX: notch.maxX, snapshot: snapshot
        )
        // In the row's own points, as its widths are (spec N-62).
        let scale = model.geometry.indicatorScale
        withAnimation(Self.animation) {
            model.setBadgeRoom(MenuBarSpace.room(notchMinX: notch.minX, occupiedEdge: edge).map { $0 / scale })
            model.setRightRoom(MenuBarSpace.rightRoom(notchMaxX: notch.maxX, occupiedEdge: rightEdge).map { $0 / scale })
        }
    }

    /// A side folded to its white line opens, with the usual animation, when the pointer reaches
    /// the line (spec B-18). - Returns: true if a side just opened.
    func unfoldSideIfNeeded(at point: CGPoint, layout: IndicatorLayout, inRow: Bool) -> Bool {
        guard inRow else { return false }
        let notch = model.rowRect
        let reach: CGFloat = 4
        if layout.folds.left, ((notch.minX - layout.leftWidth - reach)...notch.minX).contains(point.x) {
            withAnimation(Self.animation) { model.setBadgesUnfolded(true) }
            updateCollapsedInteraction()
            return true
        }
        if layout.folds.right, (notch.maxX...(notch.maxX + layout.rightWidth + reach)).contains(point.x) {
            withAnimation(Self.animation) { model.setRightUnfolded(true) }
            updateCollapsedInteraction()
            return true
        }
        return false
    }
}
