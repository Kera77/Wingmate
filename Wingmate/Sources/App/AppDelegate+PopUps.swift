import AppKit

extension AppDelegate {
    /// Each of Wingmate's pop-ups follows its Pop up / Quiet / Off (spec E-44, E-45).
    func wirePopUpLevels(_ notices: NoticeService, services: AppServices) {
        let notifications = services.notifications
        let preferences = notifications.preferences
        notices.level = { preferences.level($0) }
        notices.listQuietly = { notice in
            notifications.present(
                title: notice.title, body: notice.detail, appIdentifier: AppInfo.bundleIdentifier, kind: notice.alert
            )
        }
        services.calendar.announces = { preferences.level(.meeting) == .popUp }
    }
}
