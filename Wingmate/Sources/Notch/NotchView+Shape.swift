import SwiftUI

// MARK: - Shape (spec N-11, N-12)

extension NotchView {
    var cornerRadius: CGFloat {
        if model.isExpanded, model.isPreview {
            return settings.roundedNotch ? NotchCorners.radius(notchHeight: geometry.notchSize.height) : 10
        }
        if model.isExpanded { return 24 }
        if isCapsule { return NotchCorners.radius(notchHeight: geometry.notchSize.height) }
        if hud.display != nil { return 10 }
        if calls.call != nil, calls.isComposing { return 20 }
        return isTall ? 16 : 10
    }

    /// A notification or a line hanging below makes the closed notch taller.
    private var isTall: Bool {
        // A call rings in the notch's own row; only its message field hangs below (spec P-8).
        if calls.call != nil { return calls.isComposing }
        // In Wings mode the small notices stay at the notch's height beside it (spec PV-13, PV-37).
        if wingsPeek != nil { return false }
        return (notifications.peek != nil && !settings.noticesBeside)
            || devices.current != nil || shownNotice != nil
            // An AI ring unfolded sideways (spec PV-58) or the recording's Stop drop nothing down.
            || labelIndex.map { labelHeight(of: $0) > 0 } == true
            // A badge's list drops down like the others, also from a pill (spec D-23).
            || hoveredBadgeHeight != nil
            // A shortcut chain's or the screenshot modes' bar drops down too: from a pill it takes
            // the notch's corners, not the resting capsule's, so its end tiles show (spec D-30).
            || showsScreenshotPeek
    }

    /// Only the closed notch's resting state, one row high, is a capsule (spec N-11): as soon
    /// as anything unfolds below it, it straightens out, and back again.
    var isCapsule: Bool { settings.roundedNotch && !model.isExpanded && !isTall }

    /// On a display without a notch, a capsule floating below the top edge (spec D-7).
    var isPill: Bool { settings.externalStyle == .pill && !geometry.hasPhysicalNotch }

    /// The modules the strip shows (spec MS-5).
    var stripFeatures: [FeatureID] { ModuleStripChoice.features(from: settings.listedFeatures) }

    /// The strip under the closed notch, or under the preview (spec MS-1, PV-6).
    var showsStrip: Bool {
        if model.isExpanded {
            return model.isPreview && !model.isShowingDropZone && settings.moduleStrip && stripFeatures.count > 1
        }
        return model.isShowingStrip
    }

    /// This display's design: notchless displays may have their own (spec D-56).
    var design: NotchDesign { DisplayLook.shared.design(settings.design, hasNotch: geometry.hasPhysicalNotch) }

    /// Black over glass: the black reaches the menu bar's line; a pill's panel starts a gap lower (spec D-55).
    var splitRow: CGFloat { geometry.blackRowHeight - (isPill ? Self.pillGap : 0) }

    /// The resting pill in the open panel's liquid glass instead of black (spec D-57).
    var isGlassPill: Bool { isPill && isRestingPill && design == .glass && DisplayLook.shared.glassPill }

    /// The resting pill looks raised off the menu bar; drawn by the content's window only (spec D-67).
    var isRaisedPill: Bool { layer == .content && isPill && isRestingPill && DisplayLook.shared.raisedPill }

    /// Liquid glass: what stands beside the resting notch is glass too, on every display; the bare
    /// notch stays black (spec D-63). A pill has its own switch (spec D-57).
    private var hasGlassSides: Bool {
        !isPill && isRestingPill && design == .glass && collapsedSize.width > geometry.notchSize.width
    }

    /// The gap between a pill and the top edge, and between it and the menu bar's bottom.
    static var pillGap: CGFloat { 3 }

    /// A resting pill sits in the middle of the menu bar, with the same gap above and below: it
    /// is two gaps shorter than the notch row, its content centred (spec D-7).
    var pillTrim: CGFloat { isPill && !model.isExpanded && !isTall ? 2 * Self.pillGap : 0 }

    var capsule: NotchCorners.Capsule {
        guard isCapsule, !isPill else { return NotchCorners.Capsule(width: size.width, shift: 0) }
        return NotchCorners.capsule(
            width: size.width, offset: collapsedOffset, notchWidth: geometry.notchSize.width, radius: cornerRadius,
            onlyWhereShown: settings.roundOnlyWhereShown
        )
    }

    /// The chosen design shows on the open panel and on whatever unfolds from the closed notch; at
    /// rest the notch stays black like the hardware (spec D-3, D-58).
    var showsDesign: Bool {
        if model.isExpanded { return !model.isPreview || design == .glass }
        return showsClosedDesign
    }

    /// In the order the closed notch shows things. What stays one row high (beside the notch, the
    /// HUD, a call) is glass only in Liquid glass: the others keep their top row black (spec D-58).
    private var showsClosedDesign: Bool {
        let isGlass = design == .glass
        if hud.display != nil { return isGlass }
        if calls.call != nil { return isGlass || calls.isComposing }
        if wingsPeek != nil { return isGlass || wingsTaskHeight > 0 }
        // Whatever hangs under the menu bar's line has the design, with no exception (spec D-62).
        if notifications.peek != nil || devices.current != nil || showsScreenshotPeek { return true }
        if hoveredBadgeHeight != nil || shownNotice != nil { return true }
        return labelIndex.map { isGlass || labelHeight(of: $0) > 0 } ?? false
    }

    /// Something that came by itself hangs under the closed notch: outside Liquid glass only its
    /// top row is black, with a short fade (spec D-25).
    private var isPeekDesign: Bool {
        !model.isExpanded
            && (notifications.peek != nil || devices.current != nil || shownNotice != nil || calls.call != nil)
    }

    /// Where the black top row ends and the rim light starts; one row of glass has its rim all
    /// round (spec D-57, D-58).
    private var designTopRow: CGFloat {
        if design == .glass, model.isExpanded ? model.isPreview : !isTall { return 0 }
        if isPeekDesign { return geometry.notchSize.height }
        return design == .split ? splitRow : geometry.menuBarHeight
    }

    /// A pill one row high, with or without the rounded-notch setting.
    var isRestingPill: Bool {
        !model.isExpanded && !isTall
    }

    /// Over a full-screen app nothing shows until the pointer reaches the top edge (spec N-12);
    /// a call and the volume or brightness still do.
    var isHiddenForFullScreen: Bool {
        model.isHiddenForFullScreen && !model.isExpanded && calls.call == nil && !model.reveal.hintsOpening
            // Announcements stay away from a full-screen app (spec HA-4).
            && (hud.display == nil || hud.display?.isAnnouncement == true)
    }

    /// The panel's outline; while a tray file is dragged out, the top row keeps its width (spec FT-34).
    var shape: NotchPanelShape {
        NotchPanelShape(
            base: baseShape, sides: model.traySides,
            topRow: design == .split ? splitRow : geometry.menuBarHeight, radius: cornerRadius
        )
    }

    private var pillRadius: CGFloat { (size.height - pillTrim) / 2 }

    private var baseShape: UnevenRoundedRectangle {
        if isPill {
            // A capsule only at rest; anything dropping down or open has the notch's own corners,
            // the top ones as round as the bottom ones (spec D-7, D-23).
            let radius = isCapsule || isRestingPill ? pillRadius : cornerRadius
            return UnevenRoundedRectangle(
                topLeadingRadius: radius, bottomLeadingRadius: radius, bottomTrailingRadius: radius, topTrailingRadius: radius,
                style: .continuous
            )
        }
        guard isCapsule else {
            // Wider than the top row: the top corners round like the bottom ones (spec M-31).
            let top = model.isExpanded && !model.isPreview && sideWidth > anchoredSideWidth ? cornerRadius : 0
            return UnevenRoundedRectangle(
                topLeadingRadius: top, bottomLeadingRadius: cornerRadius, bottomTrailingRadius: cornerRadius,
                topTrailingRadius: top, style: .continuous
            )
        }
        // A side that is not round keeps the resting notch's small corner (spec N-13).
        let outline = capsule
        let leading = outline.roundsLeading ? cornerRadius : 0
        let trailing = outline.roundsTrailing ? cornerRadius : 0
        return UnevenRoundedRectangle(
            topLeadingRadius: leading,
            bottomLeadingRadius: outline.roundsLeading ? cornerRadius : Self.restingRadius,
            bottomTrailingRadius: outline.roundsTrailing ? cornerRadius : Self.restingRadius,
            topTrailingRadius: trailing,
            style: .continuous
        )
    }

    /// The bottom corners of the closed notch when it is not rounded.
    static var restingRadius: CGFloat { 10 }
}

// MARK: - Design (spec D-1, D-14)

extension NotchView {
    var designBackground: some View {
        designFill.opacity(glassOpacity)
    }

    private var designFill: some View {
        DesignBackground(
            design: design, shape: shape, isOpen: showsDesign || isGlassPill || hasGlassSides, layer: layer,
            // The panel's opacity is for the open panel only (spec D-25): a drop-down under the
            // closed notch (a badge's list, a counter's) and the Wings keep full glass, readable (spec B-20).
            openOpacity: model.isExpanded && !model.isPreview ? settings.panelOpacity : 1,
            topRow: designTopRow,
            glassTint: wallpaperTone.tint(for: geometry.screenFrame),
            glassAccent: settings.glassAccent, accentStrength: settings.glassAccentStrength, refined: true,
            isPeek: isPeekDesign, pillRadius: isPill && isRestingPill ? pillRadius : nil
        )
    }

    /// The glass window's design is hidden while the switcher moves (spec AS-18).
    var glassOpacity: Double { layer == .glass && model.hidesGlass ? 0 : 1 }
}

extension NotchView {
    /// Only while the menu bar's gradient follows the notch (spec MB-28).
    @ViewBuilder var notchBandReporter: some View {
        if layer == .content, MenuBarTintService.shared.style.isFollowingNotch {
            Color.clear.modifier(NotchBandReporter(
                offset: collapsedOffset + capsule.shift - model.traySides.offset,
                width: capsule.width - model.traySides.left - model.traySides.right, screen: geometry.screenFrame
            ))
        }
    }

    var size: CGSize {
        if model.isExpanded { return model.openSize }
        // The opening starts from the hardware notch itself (spec N-43).
        return model.reveal.opensFromNotch ? model.rowSize : hinted(collapsedSize)
    }
}

/// The panel, or with the Tray's side strips beside it: the top row stays as wide as the panel
/// without them and the strips hang beside it from under the row, with round outer corners (spec FT-34).
struct NotchPanelShape: Shape {
    var base: UnevenRoundedRectangle
    /// How far the body reaches beside the top row (spec FT-34, FT-60).
    var sides = WingsSides(left: 0, right: 0)
    var topRow: CGFloat = 0
    var radius: CGFloat = 0

    /// The corners round and straighten smoothly (spec M-31).
    var animatableData: UnevenRoundedRectangle.AnimatableData {
        get { base.animatableData }
        set { base.animatableData = newValue }
    }

    func path(in rect: CGRect) -> Path {
        let added = sides.left + sides.right
        guard added > 0, rect.width > added, rect.height > topRow + radius else { return base.path(in: rect) }
        let row = CGRect(x: rect.minX + sides.left, y: rect.minY, width: rect.width - added, height: topRow + radius)
        let body = CGRect(x: rect.minX, y: rect.minY + topRow, width: rect.width, height: rect.height - topRow)
        let top = UnevenRoundedRectangle(
            topLeadingRadius: base.cornerRadii.topLeading, topTrailingRadius: base.cornerRadii.topTrailing, style: .continuous
        )
        let lower = UnevenRoundedRectangle(
            topLeadingRadius: radius, bottomLeadingRadius: base.cornerRadii.bottomLeading,
            bottomTrailingRadius: base.cornerRadii.bottomTrailing, topTrailingRadius: radius, style: .continuous
        )
        return top.path(in: row).union(lower.path(in: body))
    }
}
