import AppKit
import Foundation

/// Exporting and importing the settings as a JSON file (spec BI-1…BI-8). An import is applied at
/// the next launch, before anything reads the settings, so nothing running can write over it.
enum SettingsBackup {
    static let formatVersion = 1
    static let kind = "Wingmate Settings"

    enum Failure: LocalizedError {
        case notWingmate
        case newerFormat

        var errorDescription: String? {
            switch self {
            case .notWingmate: "This is not a Wingmate settings file."
            case .newerFormat: "This file comes from a newer Wingmate. Update Wingmate first."
            }
        }
    }

    // MARK: - What goes into the file (BI-3, BI-4)

    /// The Notes draft, only with Include notes (BI-3).
    static let noteKeys: Set<String> = ["notesDraft", "notesDraftHTML"]

    /// State, content and anything tied to a sign-in: never in the file (BI-4).
    static let excludedKeys: Set<String> = [
        "aiClaudeAccount", "aiClaudeModels", "announcedMeetings", "askedAccessibility", "calculatorText", "claudeIndicatorDismissed",
        "claudeSessionPinned", "gptSessionPinned", "gemSessionPinned",
        "claudeUsageAccounts", "claudeUsageAlertState", "claudeUsageNotified",
        "dismissedCountdowns", "keepAwakeLast", "keepAwakeResume", "lastFeature", "lastRunVersion", "moduleHistory",
        "meetingNotes", "notesFavorites", "notesNote", "settingsLastTab", "taskIndicatorDismissedOverdue", "taskIndicatorHiddenIDs",
        "taskIndicatorLater", "taskIndicatorSnooze", "testPlanAnnounced", "weatherForecast",
        "weatherLastMorning", "appleShortcuts.lastRuns", "batteryKnownDevices", "renameWelcomePending",
        "screenshotEditorFrame",
        // Personal: addresses, where you are, folders, and commands that may hold a key (spec BI-9).
        "mailAccounts", "weatherCity", "weatherPlaceName", "terminalCommands", "terminalTabs", "menuBarWallpaperOriginals",
        // A note half saved to Apple Notes, a running timer's name, and what stands in the menu bar (spec BI-10).
        "notesUnfinishedWrite", "toolsState", "menuBarKnownIcons", "terminalSelectedTab", "traySelectedFolder",
        lastImportKey
    ]
    /// Names of sites, calendars, lists, places and people's own texts: only when asked for, with the notes (BI-10).
    static let personalKeys: Set<String> = [
        "aiTemplates", "automationRules", "badgeApps", "badgeHidden", "bookingCalendar", "clipboardPageLinkSites", "displayNames",
        "focusMacNames", "focusMacNamesSource", "mailPrimaryLabel", "meetingNoteFolders", "menuBarHiddenIcons", "notesFolder",
        "notificationApps", "notificationRules", "notificationSites", "notificationWebAppSites", "remindersLeftSource", "remindersList",
        "remindersRightSource", "spencer.assignments", "weatherPlaces"
    ]
    static let personalPrefix = "appleShortcuts."
    static let excludedPrefixes = [
        "claudeUsageAlertState.", "NS", "Apple", "com.apple", "WebKit", "onboarding.", "renameMigration.", "testPlan", "whatsNew."
    ]
    /// A safety net for anything secret a later version might keep in the settings.
    static let excludedWords = ["token", "password", "secret", "credential", "cookie"]

    static let lastImportKey = "settingsBackup.lastImport"

    static func isExported(_ key: String, includeNotes: Bool) -> Bool {
        if noteKeys.contains(key) { return includeNotes }
        if excludedKeys.contains(key) || excludedPrefixes.contains(where: key.hasPrefix) { return false }
        if personalKeys.contains(key) || key.hasPrefix(personalPrefix) { return includeNotes }
        let lower = key.lowercased()
        return !excludedWords.contains(where: lower.contains)
    }

    // MARK: - File format (BI-2)

    static func fileData(values: [String: Any], includeNotes: Bool, appVersion: String, date: Date = Date()) throws -> Data {
        var settings: [String: Any] = [:]
        for (key, value) in values where isExported(key, includeNotes: includeNotes) {
            if let encoded = encode(value) { settings[key] = encoded }
        }
        let root: [String: Any] = [
            "kind": kind, "format": formatVersion, "appVersion": appVersion,
            "exported": ISO8601DateFormatter().string(from: date), "includesNotes": includeNotes, "settings": settings
        ]
        return try JSONSerialization.data(withJSONObject: root, options: [.prettyPrinted, .sortedKeys])
    }

    struct Contents {
        var values: [String: Any]
        var skipped: Int
        var includesNotes: Bool
    }

    static func contents(of data: Data) throws -> Contents {
        guard let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              root["kind"] as? String == kind, let settings = root["settings"] as? [String: Any]
        else { throw Failure.notWingmate }
        guard (root["format"] as? Int ?? 0) <= formatVersion else { throw Failure.newerFormat }
        let includesNotes = root["includesNotes"] as? Bool ?? false
        var values: [String: Any] = [:]
        var skipped = 0
        for (key, value) in settings {
            if isExported(key, includeNotes: true), let decoded = decode(value) {
                values[key] = decoded
            } else {
                skipped += 1
            }
        }
        return Contents(values: values, skipped: skipped, includesNotes: includesNotes)
    }

    /// Plain JSON for everything; data and dates are tagged so they come back as they were.
    static func encode(_ value: Any) -> Any? {
        switch value {
        case let data as Data: return ["$data": data.base64EncodedString()]
        case let date as Date: return ["$date": date.timeIntervalSince1970]
        case let array as [Any]: return array.compactMap(encode)
        case let dictionary as [String: Any]: return dictionary.compactMapValues(encode)
        case is String, is NSNumber: return value
        default: return nil
        }
    }

    static func decode(_ value: Any) -> Any? {
        switch value {
        case let dictionary as [String: Any]:
            if dictionary.count == 1, let text = dictionary["$data"] as? String { return Data(base64Encoded: text) }
            if dictionary.count == 1, let seconds = dictionary["$date"] as? Double { return Date(timeIntervalSince1970: seconds) }
            return dictionary.compactMapValues(decode)
        case let array as [Any]: return array.compactMap(decode)
        case is NSNull: return nil
        default: return value
        }
    }

    /// The import replaces the settings (BI-5): what the file lacks goes back to its default, the
    /// Notes draft stays unless the file has one (BI-3).
    static func apply(_ contents: Contents, to defaults: UserDefaults, current: [String: Any]) {
        for key in current.keys where isExported(key, includeNotes: contents.includesNotes) && contents.values[key] == nil {
            defaults.removeObject(forKey: key)
        }
        for (key, value) in contents.values where contents.includesNotes || !noteKeys.contains(key) {
            defaults.set(value, forKey: key)
        }
    }

    // MARK: - On this Mac

    static var domainName: String { AppInfo.bundleIdentifier }

    static func currentValues(_ defaults: UserDefaults = .standard) -> [String: Any] {
        defaults.persistentDomain(forName: domainName) ?? [:]
    }

    static var folder: URL {
        let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSTemporaryDirectory())
        return support.appendingPathComponent("Wingmate", isDirectory: true)
    }
    static var pendingFile: URL { folder.appendingPathComponent("pending-settings-import.json") }
    static var backupsFolder: URL { folder.appendingPathComponent("Backups", isDirectory: true) }

    static func export(to url: URL, includeNotes: Bool) throws {
        let data = try fileData(values: currentValues(), includeNotes: includeNotes, appVersion: AppInfo.version)
        try data.write(to: url, options: .atomic)
        DiagnosticsLog.append("settings", "exported notes=\(includeNotes)")
    }

    /// Checks the file, saves the current settings as a backup and leaves the file for the next
    /// launch (BI-5, BI-6).
    static func stageImport(from url: URL) throws -> Contents {
        let data = try Data(contentsOf: url)
        let contents = try contents(of: data)
        try FileManager.default.createDirectory(at: backupsFolder, withIntermediateDirectories: true)
        let stamp = ISO8601DateFormatter().string(from: Date()).replacingOccurrences(of: ":", with: "-")
        let backup = try fileData(values: currentValues(), includeNotes: true, appVersion: AppInfo.version)
        try backup.write(to: backupsFolder.appendingPathComponent("Settings before import \(stamp).json"), options: .atomic)
        pruneBackups()
        try data.write(to: pendingFile, options: .atomic)
        return contents
    }

    /// The newest backup made before an import (BI-5).
    static var latestBackup: URL? {
        let files = (try? FileManager.default.contentsOfDirectory(at: backupsFolder, includingPropertiesForKeys: nil)) ?? []
        return files.filter { $0.pathExtension == "json" }.max { $0.lastPathComponent < $1.lastPathComponent }
    }

    static func stageRestore() throws {
        guard let backup = latestBackup else { return }
        let data = try Data(contentsOf: backup)
        _ = try contents(of: data)
        try data.write(to: pendingFile, options: .atomic)
        // Restored once; the one before it is next.
        try? FileManager.default.removeItem(at: backup)
    }

    private static func pruneBackups(keeping count: Int = 5) {
        let files = (try? FileManager.default.contentsOfDirectory(at: backupsFolder, includingPropertiesForKeys: nil)) ?? []
        let sorted = files.filter { $0.pathExtension == "json" }.sorted { $0.lastPathComponent > $1.lastPathComponent }
        for old in sorted.dropFirst(count) { try? FileManager.default.removeItem(at: old) }
    }

    /// Runs at launch, before anything reads the settings (BI-6). Only the outcome is logged (BI-8).
    static func applyPendingImport(defaults: UserDefaults = .standard) {
        guard !AppInfo.isRunningTests, let data = try? Data(contentsOf: pendingFile) else { return }
        try? FileManager.default.removeItem(at: pendingFile)
        do {
            let contents = try contents(of: data)
            apply(contents, to: defaults, current: currentValues(defaults))
            defaults.set("\(contents.values.count) settings imported, \(contents.skipped) skipped", forKey: lastImportKey)
            DiagnosticsLog.append("settings", "imported=\(contents.values.count) skipped=\(contents.skipped)")
        } catch {
            DiagnosticsLog.append("settings", "import failed")
        }
    }

    /// Quits and opens Wingmate again once this process is gone.
    @MainActor
    static func relaunch() {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/bin/sh")
        process.arguments = [
            "-c", "while /bin/kill -0 \"$1\" 2>/dev/null; do /bin/sleep 0.2; done; /usr/bin/open \"$2\"",
            "sh", String(ProcessInfo.processInfo.processIdentifier), Bundle.main.bundlePath
        ]
        try? process.run()
        NSApp.terminate(nil)
    }
}
