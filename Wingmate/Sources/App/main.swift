import AppKit

MainActor.assumeIsolated {
    // First of all: whatever asks for NSApp later gets this one (spec D-78).
    let app = WingmateApplication.shared
    if AppInfo.isUITesting {
        // Every UI test starts from empty settings of its own (spec U-25).
        UITestFixtures.resetSettings()
    } else {
        // Before anything reads settings or files under the new name (spec RN-2).
        RenameMigration.runIfNeeded()
        // An import waiting since the last quit, before anything reads the settings (spec BI-6).
        SettingsBackup.applyPendingImport()
    }
    let delegate = AppDelegate()
    app.delegate = delegate
    // The Dev window build has a Dock icon to quit it by (spec U-16).
    app.setActivationPolicy(AppInfo.isDevWindow ? .regular : .accessory)
    app.run()
}
