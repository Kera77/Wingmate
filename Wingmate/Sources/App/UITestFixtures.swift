import AppKit
import SwiftUI

/// What the UI tests run on (spec U-25, U-27): empty settings of the test build's own, fixed data in
/// place of the Mac's sources, and commands from the tests that bring up the small drop-downs. They come as
/// a distributed notification, not a `wingmate://` link: the test runner would relaunch the app for a link,
/// and the installed Wingmate could catch it.
@MainActor
enum UITestFixtures {
    /// Only the `.uitest` build gets here: its own settings domain, never the Dev build's or the installed one's.
    static func resetSettings() {
        guard AppInfo.isUITesting else { return }
        let defaults = UserDefaults.standard
        defaults.removePersistentDomain(forName: AppInfo.bundleIdentifier)
        // No tour, tips or What's new by themselves; a test turns them on with a launch argument.
        defaults.set(true, forKey: OnboardingProgress.completedKey)
        defaults.set(true, forKey: OnboardingProgress.tipsOffKey)
        defaults.set(AppInfo.version, forKey: WhatsNewProgress.lastVersionKey)
    }

    static func load(into services: AppServices) {
        let now = Date()
        services.claudeUsage.usage[ClaudeAccount.claudeCodeID] = AccountUsage(
            state: .loaded,
            limits: [
                UsageLimit(id: "five_hour", title: "Session", utilization: 42, resetsAt: now.addingTimeInterval(2 * 3600)),
                UsageLimit(id: "seven_day", title: "Week", utilization: 17, resetsAt: now.addingTimeInterval(4 * 86400))
            ],
            lastUpdated: now
        )
        services.battery.showForUITests([
            BatteryDevice(id: "uitest-mac", name: "MacBook Pro", kind: .mac, level: 76, isCharging: true),
            BatteryDevice(id: "uitest-mouse", name: "Magic Mouse", kind: .mouse, level: 55)
        ])
    }

    private static func addTrayFiles(to tray: TrayStore) {
        tray.add(["One", "Two", "Three"].map { name in
            let url = FileManager.default.temporaryDirectory.appending(path: "Wingmate UITest \(name).txt")
            try? Data(name.utf8).write(to: url)
            return url
        })
    }

    /// The tests' commands: `account`, `ask`, `spencer`, `download`, `trayFiles`, `open:<FeatureID>` (WingmateUITestCase.send).
    static let commandName = Notification.Name("com.peterkereki.Wingmate.uitest.command")

    static func handle(_ command: String, services: AppServices, manager: NotchManager?) {
        switch command {
        // A second Claude account, for the AI module's account menu (spec AI-53).
        case "account": services.claudeUsage.accounts.append(ClaudeAccount(id: "uitest-work", name: "Work"))
        case "ask": services.notices.showQuestion(askNotice())
        case "spencer": services.notices.show(spencerNotice())
        case "download": services.notices.showDownload(FileManager.default.temporaryDirectory.appending(path: "Wingmate UITest.zip"))
        // Three files to pick together in the Tray (spec FT-59).
        case "trayFiles": addTrayFiles(to: services.tray)
        default:
            guard command.hasPrefix("open:"), let feature = FeatureID(rawValue: String(command.dropFirst(5))) else { return }
            manager?.open(feature, pinned: true)
        }
    }

    private static func askNotice() -> StickyNotice {
        var notice = StickyNotice(title: "Claude needs you", detail: "uitest", date: Date(), isQuestion: true)
        notice.request = "swift test --filter UITestFixtures\n&& echo done"
        notice.reply = ClaudeReplyRequest(
            replyPath: FileManager.default.temporaryDirectory.appending(path: "wingmate-uitest.reply").path,
            kind: .permission, choices: [ClaudeReplyRequest.allow, ClaudeReplyRequest.deny]
        )
        return notice
    }

    private static func spencerNotice() -> StickyNotice {
        let start = Date()
        return StickyNotice(
            title: "Switching to Desk", detail: "UITest display", date: start, symbol: SpencerMenu.symbol, sourceName: "Spencer",
            countdown: DateInterval(start: start, duration: 60), alert: .spencer
        )
    }
}

extension AppDelegate {
    /// The notch alone in its window, on fixed data: no background service looks at the Mac (spec U-27).
    func startForUITests() {
        guard AppInfo.isUITesting else { return }
        let notices = services.notices
        notices.connect(services.notifications)
        wirePopUpLevels(notices, services: services)
        NSApp.mainMenu = EditMenu.make()
        UITestFixtures.load(into: services)
        services.chat.claudeUsage = services.claudeUsage
        let manager = NotchManager(services: services) { [weak self] in self?.settingsWindow.show() }
        manager.start()
        notchManager = manager
        startOnboarding(manager)
        DevPointer.start()
        DistributedNotificationCenter.default().addObserver(
            forName: UITestFixtures.commandName, object: nil, queue: .main
        ) { [services] note in
            guard let command = note.object as? String else { return }
            MainActor.assumeIsolated { UITestFixtures.handle(command, services: services, manager: manager) }
        }
    }
}

extension View {
    /// One element the UI tests find by `identifier`, holding the view's own elements (spec U-26).
    func uiTestGroup(_ identifier: String) -> some View {
        accessibilityElement(children: .contain).accessibilityIdentifier(identifier)
    }
}
