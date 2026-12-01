import CoreGraphics
import SwiftUI

// MARK: - Arranging the Home in the notch (spec HT-60…HT-68)

extension NotchViewModel {
    /// Taller for an opened conversation (spec E-39) and for the tile drawer (spec HT-61).
    func fitted(_ base: CGSize) -> CGSize {
        var size = base
        if currentFeature == .notifications, !isShowingNotifications, !isShowingSettings, let needed = ChatFit.shared.neededHeight {
            size.height = min(max(size.height, needed), geometry.maxModuleSize.height)
        }
        if currentFeature == .home, isTileDrawerOpen, !isLarge, !isShowingOverlayPage, !isShowingSettings {
            size.height = min(size.height + tileDrawerHeight, geometry.maxModuleSize.height)
        }
        return size
    }

    /// The tile drawer's height under the Home (spec HT-61).
    var tileDrawerHeight: CGFloat { max(220, geometry.expandedSize.height * 0.8) }

    /// Arrange starts on the Home; with the drawer to add tiles from (spec HT-60, HT-61, HT-64).
    func startArranging(drawer: Bool) {
        guard isExpanded else { return }
        if currentFeature != .home { select(.home) }
        tileOpening = nil
        isArrangingHome = true
        if drawer {
            isTileDrawerOpen = true
            holdsForTyping = true
        }
        DiagnosticsLog.append("home", drawer ? "tile drawer opened" : "arranging")
    }

    /// Done, Esc or the notch closing (spec HT-64).
    func stopArranging() {
        isTileDrawerOpen = false
        isArrangingHome = false
    }

    func setTileDrawerOpen(_ open: Bool) {
        guard isTileDrawerOpen != open else { return }
        isTileDrawerOpen = open
        if open {
            isArrangingHome = true
            holdsForTyping = true
        }
    }

    /// What leaving a module ends: the tile's way back, the Cleaner, the module pin, arranging.
    func moduleChanged() {
        leaveTileIfMoved()
        leaveCleanerIfMoved()
        releaseModulePin()
        leaveArrangeIfMoved()
    }

    /// Another module: arranging ends (spec HT-64).
    func leaveArrangeIfMoved() {
        guard currentFeature != .home, isArrangingHome || isTileDrawerOpen else { return }
        stopArranging()
    }
}
