import CoreGraphics
import SwiftUI

// MARK: - Arranging the Home in the notch (spec HT-60…HT-68)

extension NotchViewModel {
    /// Taller for an opened conversation (spec E-39), the tile drawer (spec HT-61) and New task's
    /// pickers (spec R-47).
    func fitted(_ base: CGSize) -> CGSize {
        var size = base
        if currentFeature == .notifications, !isShowingNotifications, !isShowingSettings, let needed = ChatFit.shared.neededHeight {
            size.height = min(max(size.height, needed), geometry.maxModuleSize.height)
        }
        let showsHome = currentFeature == .home && !isLarge && !isShowingOverlayPage && !isShowingSettings
        // Arranging: one row more than the Home's size, for the free row to drop into (spec HT-79).
        if showsHome, isArrangingHome {
            size.height = min(size.height + arrangeRowHeight(width: size.width), geometry.maxModuleSize.height)
        }
        // New task's open day and time pickers fit without scrolling, until Enter (spec R-47).
        if currentFeature == .reminders, !isShowingSettings, !isEditingReminder, reminderPickerHeight > 0 {
            size.height = min(size.height + reminderPickerHeight, geometry.maxModuleSize.height)
        }
        if showsHome, isTileDrawerOpen {
            size.height = min(size.height + tileDrawerHeight, geometry.maxModuleSize.height)
        }
        return size
    }

    /// One row of the five-column grid arranging shows at this panel width (spec HT-79).
    func arrangeRowHeight(width: CGFloat) -> CGFloat {
        HomeLayout.cell(width: width - 2 * HomeLayout.sidePadding, columns: HomeLayout.columns) + HomeLayout.gap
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
        pinChosenModule()
        leaveArrangeIfMoved()
    }

    /// Another module: arranging ends (spec HT-64).
    func leaveArrangeIfMoved() {
        guard currentFeature != .home, isArrangingHome || isTileDrawerOpen else { return }
        stopArranging()
    }
}
