import CoreGraphics
import Observation

/// Whether the search has results to make room for; without any, the notch is only as tall as the
/// field (spec SF-8).
@MainActor
@Observable
final class SearchFit {
    static let shared = SearchFit()

    static let fieldHeight: CGFloat = 36
    /// The field with the gap above it and the page's bottom margin.
    static let barHeight: CGFloat = 4 + fieldHeight + 12

    var showsResults = false
}

extension NotchViewModel {
    /// The search shows nothing but its field.
    var isSearchBarOnly: Bool { currentFeature == .search && !SearchFit.shared.showsResults }

    /// The search's tip waits for the results: the bar has no room for it (spec SF-8).
    var showsFirstUseTip: Bool { isExpanded && !isPreview && !showsMeetingNote && !isSearchBarOnly }

    /// As wide as with results, so the panel only grows downwards (spec SF-8).
    var searchBarSize: CGSize {
        let resized = moduleSizes.size(of: .search, on: screenName)?.width ?? 0
        let width = min(max(resized, geometry.mediumSize.width), geometry.maxModuleSize.width)
        var height = geometry.menuBarHeight + SearchFit.barHeight
        // Black over glass starts the content a little under its line (spec D-27).
        if DisplayLook.shared.design(settings.design, hasNotch: geometry.hasPhysicalNotch) == .split {
            height += max(geometry.blackRowHeight - geometry.menuBarHeight, 0) + 4
        }
        // The way back to the Home or to the Help above the field.
        if tileOpening != nil { height += 28 }
        if HelpReturn.shared.link == .module(.search) { height += 28 }
        return CGSize(width: width, height: height)
    }
}
