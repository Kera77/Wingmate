import Foundation

extension NotchViewModel {
    /// Held open until a click outside: by the settings or by typing.
    var isHeldByClick: Bool { holdsForSettings || holdsForTyping }

    /// The indicator whose drop-down is shown: the items beside the notch open on hover, also with
    /// swipe drop-downs on (spec DS-5).
    var shownIndicator: Int? { hoveredIndicator }
    /// The badge whose list is shown (spec DS-5).
    var shownBadge: String? { hoveredBadge }

    func setHovered(indicator: Int?) {
        if indicator != hoveredIndicator {
            heldLabelHeight = nil
            hoveredSessionProject = nil
        }
        hoveredIndicator = indicator
    }

    /// Keeps the hovered list at least `height` tall until the pointer leaves it (spec R-30).
    func holdLabel(height: CGFloat) {
        if heldLabelHeight.map({ height > $0 }) ?? true { heldLabelHeight = height }
    }

    func setHovered(badge: String?) {
        hoveredBadge = badge
    }
}

extension NotchViewModel {
    /// The module the notch opens on.
    var openingFeature: FeatureID { lastTab(of: settings.hostFeature(of: settings.initialFeature)) }

    /// The closed notch builds that module already, so it does not slide in later (spec N-37).
    func prepareOpening(_ smart: FeatureID? = nil) {
        let feature = smart ?? openingFeature
        guard !isExpanded, currentFeature != feature else { return }
        select(feature, remember: false)
    }
}
