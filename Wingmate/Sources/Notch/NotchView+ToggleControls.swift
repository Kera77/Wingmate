import AppKit
import SwiftUI

/// The controls right of the notch as quick toggle tiles (spec QT-13, QT-14): their state and
/// what a click does, given by the notch that shows the tiles.
@MainActor
struct NotchToggleControls {
    let isOn: (QuickToggle) -> Bool
    /// The tile's view, for the menus that drop down under it.
    let perform: (QuickToggle, NSView?) -> Void
}

extension NotchView {
    var toggleControls: NotchToggleControls {
        NotchToggleControls(
            isOn: { [settings, keyboardLock, model, tablets] toggle in
                switch toggle {
                case .followMouse: settings.focusFollowsMouse
                case .keyboardLock: keyboardLock.isLocked
                case .pinNotch: model.isPinned
                case .ipad: tablets.connected != nil
                case .focus: FocusModeService.shared.active != nil
                default: false
                }
            },
            perform: { [settings, keyboardLock, model, tablets, toggleSettings] toggle, view in
                switch toggle {
                case .followMouse:
                    settings.focusFollowsMouse.toggle()
                case .keyboardLock:
                    keyboardLock.toggle()
                case .pinNotch:
                    model.isPinned.toggle()
                case .ipad:
                    tablets.refresh()
                    TabletMenuBuilder(service: tablets).popUp(below: view)
                case .spencer:
                    SpencerService.shared.refresh()
                    SpencerMenuBuilder(service: .shared).popUp(below: view)
                case .focus:
                    Task {
                        await FocusModeService.shared.loadMacListIfNeeded()
                        FocusMenuBuilder(service: .shared).popUp(below: view)
                    }
                case .cleaner:
                    withAnimation(NotchController.animation) { model.openCleaner() }
                case .mixer:
                    withAnimation(NotchController.animation) { model.openMixer() }
                case .settings:
                    toggleSettings()
                default:
                    break
                }
            }
        )
    }
}
