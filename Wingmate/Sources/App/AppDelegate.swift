import AppKit
import SwiftUI

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    let settings = AppSettings()
    private lazy var notifications = NotificationService(settings: settings)
    private lazy var clipboard = ClipboardStore()
    private lazy var reminders = RemindersStore()
    private(set) lazy var services = AppServices(
        settings: settings,
        calendar: CalendarService(settings: settings),
        notifications: notifications,
        calculator: CalculatorStore(),
        notes: NotesStore(),
        reminders: reminders,
        tasks: TaskIndicator(store: reminders),
        claudeUsage: ClaudeUsageService(settings: settings) { [notifications] title, body in
            notifications.present(title: title, body: body, appIdentifier: "com.anthropic.claudefordesktop", kind: .aiUsage)
        },
        hud: HUDService(settings: settings),
        badges: BadgeService(),
        calls: CallService(settings: settings) { [notifications] in notifications.recentNotificationTitles() },
        keyboardLock: KeyboardLock(),
        shortcuts: ShortcutStore(),
        notices: NoticeService(),
        chat: ClaudeChatService(),
        battery: BatteryService(settings: settings),
        updates: UpdateService(),
        tablets: TabletDisplayService(),
        clipboard: clipboard,
        clipboardPicker: ClipboardPicker(store: clipboard),
        tray: TrayStore(),
        beeper: BeeperService(),
        devices: DeviceWatcher(settings: settings),
        switcher: SwitcherController(settings: SwitcherSettings()),
        music: MusicService(settings: settings),
        stats: StatsService(settings: settings),
        screenshots: ScreenshotService(settings: ScreenshotSettings())
    )
    lazy var settingsWindow = SettingsWindowController(
        services: services
    )
    var notchManager: NotchManager?
    private var textService: TextServiceProvider?
    private var switcherObserver: ChangeObservation?
    private var screenshotObserver: ChangeObservation?
    /// Keeps App Nap away: after a long idle time the first opening of the notch lagged while the
    /// app woke up (spec N-14). Latency-critical: after a minute or two idle the first swipe or hover
    /// still waited for the throttled app (spec N-38). Idle system sleep is still allowed.
    private let noNap = ProcessInfo.processInfo.beginActivity(
        options: [.userInitiatedAllowingIdleSystemSleep, .latencyCritical], reason: "The notch reacts to the pointer at once"
    )
    private var hotkeys: HotkeyCenter?
    private var announcer: HUDAnnouncer?
    private var toggleHotkeys: ToggleHotkeys?
    /// A finished download shows beside the notch (spec PV-57) and goes into the tray (spec FT-15).
    private lazy var downloadWatcher = DownloadWatcher { [notices = services.notices, tray = services.tray, settings] file in
        if settings.isEnabled(.tray) { tray.addDownload(file) }
        notices.showDownload(file)
    }
    /// Downloads still running stand beside the notch (spec FT-21).
    private lazy var downloadProgress = DownloadProgress { [notices = services.notices] summary in
        notices.showDownloadProgress(summary)
    }
    private var menuBarPanels: [MenuBarPopoverController] = []
    private lazy var focusFollowsMouse = FocusFollowsMouse(settings: settings)

    /// Keep Awake lets go on quit (spec KA-10).
    func applicationWillTerminate(_ notification: Notification) {
        KeepAwake.shared.stop(.quit); MenuBarTintService.shared.stop(); ExternalDisplays.shared.restore()
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        // Unit tests run inside the app host; don't put a panel on screen there. UI tests get their own start.
        guard !AppInfo.isRunningTests, !AppInfo.isUITesting else { return startForUITests() }

        // Sleep, lock and power pause or slow every background look (spec RF-9, RF-10).
        PowerMonitor.shared.start()
        services.calendar.start()
        // The sticky notice stands under a notification instead of hiding behind it (spec E-28).
        services.notices.connect(services.notifications)
        services.notifications.start()
        // Loads the open count for the menu bar icon if access was granted before; never prompts.
        services.reminders.start()
        // A Claude Code session at work makes Claude the AI in use (spec CL-20).
        services.claudeUsage.start(following: services.notices.sessions)
        // Sessions in every app, also the ones that sent no hook event yet (spec CS-9).
        services.notices.sessions.startScanning()
        // Which haptics came from the trackpad: its touches are watched from launch (spec H-9).
        Multitouch.start()
        startBadges(); MenuBarSpacerService.shared.start()
        // The Dev window leaves the system-wide parts to the Wingmate in the notch (spec U-15).
        if !AppInfo.isDevWindow {
            focusFollowsMouse.start()
            services.hud.start()
            MenuBarTintService.shared.start()
            ClaudeHook.upgradeIfNeeded(); ClaudeQuestionHook.upgradeIfNeeded(); CodexHook.upgradeIfNeeded()
        }
        services.calls.start()
        // A file a shortcut hands back goes into the Tray (spec AK-9).
        AppleShortcutsStore.shared.keepFile = { [tray = services.tray] in tray.add([$0]) }
        startDeviceAndMediaModules()
        services.updates.start(); services.chat.claudeUsage = services.claudeUsage
        let notices = services.notices
        wirePopUpLevels(notices, services: services)
        services.chat.onAnswerReady = { notices.show(.answered(by: $0.service.title, in: $0.title)) }
        showsReplyProblems(services.notifications.chatWeb, in: notices)
        NSApp.mainMenu = EditMenu.make()

        let manager = NotchManager(services: services) { [weak self] in
            self?.settingsWindow.show()
        }
        // The Help's way back from the settings window (spec AI-38).
        HelpReturn.shared.closeSettingsWindow = { [weak self] in self?.settingsWindow.close() }
        manager.start()
        notchManager = manager
        AutomationService.shared.start(calendar: services.calendar, notch: manager)
        startWatchingNotch(manager)
        startOnboarding(manager)
        announceUpdate()
        if !AppInfo.isDevWindow { offerTextService(manager) }

        // The clipboard works even when its module is not in the notch (spec CB-1).
        services.clipboard.start()
        services.clipboardPicker.present = { [weak manager] shown in manager?.showClipboardPicker(shown) }
        // The Dev window takes the shortcuts and swipes while the pointer is on it (spec U-22).
        DevPointer.start()
        services.clipboardPicker.start()
        startSwitcher(manager)
        startScreenshots(manager)
        services.beeper.start()
        services.devices.start()
        // The Displays tile needs the monitors in the Dev window too, where the HUD stays off (spec H-14, U-15).
        ExternalDisplays.shared.start()
        startToolsAndWeather()

        hotkeys = HotkeyCenter.startModules(store: services.shortcuts, manager: manager)
        guard !AppInfo.isDevWindow else { return }
        menuBarPanels = makeMenuBarPanels()
        menuBarPanels.forEach { $0.start() }
    }

    private func makeMenuBarPanels() -> [MenuBarPopoverController] {
        let calculator = services.calculator
        let notes = services.notes
        let reminders = services.reminders
        let usage = services.claudeUsage
        let chat = services.chat
        return [
            MenuBarPopoverController(feature: .calculator, panelSize: NSSize(width: 440, height: 340), settings: settings) {
                AnyView(CalculatorMenuBarView(store: calculator, state: $0))
            },
            MenuBarPopoverController(
                feature: .notes, panelSize: NSSize(width: 680, height: 440), settings: settings,
                onOpen: { notes.activate() },
                makeContent: { AnyView(NotesMenuBarView(store: notes, state: $0)) }
            ),
            MenuBarPopoverController(
                feature: .reminders,
                panelSize: NSSize(width: 400, height: 520),
                settings: settings,
                badge: Badge { reminders.access == .granted ? reminders.openCount : nil },
                onOpen: { reminders.activate() },
                makeContent: { AnyView(RemindersMenuBarView(store: reminders, state: $0)) }
            ),
            MenuBarPopoverController(
                feature: .claudeUsage,
                panelSize: NSSize(width: 340, height: 300),
                settings: settings,
                icon: StatusIcon(
                    image: { nil },
                    toolTip: { usage.limits.isEmpty ? nil : "Claude · " + usage.summary }
                ),
                onOpen: { usage.refreshIfStale() },
                makeContent: { AnyView(ClaudeUsageMenuBarView(service: usage, state: $0)) }
            ),
            MenuBarPopoverController(
                feature: .claudeChat,
                panelSize: NSSize(width: 640, height: 470),
                settings: settings,
                icon: StatusIcon(image: { nil }, toolTip: { "AI" }),
                onOpen: { chat.isVisibleInMenuBar = true },
                onClose: { chat.isVisibleInMenuBar = false },
                makeContent: { AnyView(ClaudeChatMenuBarView(service: chat, state: $0)) }
            )
        ]
    }

    /// After an update: in the notifications (spec U-5); under the notch stands What's new (spec WN-6).
    /// Shown once the notch exists, so it really appears.
    private func announceUpdate() {
        guard let previous = services.updates.versionUpdatedFrom() else { return }
        DiagnosticsLog.append("updates", "now running \(AppInfo.version), updated from \(previous)")
        let notifications = services.notifications
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
            guard notifications.preferences.isOn(.updates) else { return }
            notifications.present(
                title: "Wingmate updated", body: "Version \(AppInfo.version) is running.", appIdentifier: AppInfo.bundleIdentifier,
                kind: .updates
            )
        }
    }

    /// The window switcher: its shortcut and the trackpad swipe (spec AS-8, AS-11).
    private func startSwitcher(_ manager: NotchManager) {
        let switcher = services.switcher
        switcher.present = { [weak manager] shown in manager?.showSwitcher(shown) }
        switcher.displayFrame = { NotchManager.pointerDisplayFrame() }
        switcher.start()
        startModuleSwitcher(manager)
        let follow: @MainActor @Sendable () -> Void = {
            let settings = switcher.settings
            TrackpadSwipe.fingers = settings.isOn ? settings.swipeFingers : 0
            TrackpadSwipe.upFingers = settings.moduleSwitcherOn ? settings.moduleFingers : 0
            // The Space swipe draws the notch in (spec N-39); not needed with Reduce motion.
            TrackpadSwipe.spaceFingers = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion ? 0 : SpaceSwipe.systemFingers()
            TrackpadSwipe.missionFingers = SpaceSwipe.missionControlFingers()
            // The trackpad is only listened to while something uses it (spec AS-12, QS-1, N-39, N-71).
            guard TrackpadSwipe.isWanted else { return }
            let modules = switcher.modules
            TrackpadSwipe.start { [weak manager] event in
                MainActor.assumeIsolated {
                    // Moves and ends go to both: each acts only on its own gesture.
                    // A swipe starts only in the Wingmate the pointer is on (spec U-22).
                    if event.startsSwipe, !DevPointer.ownsInput { return }
                    switch event {
                    case .touched(let mode): switcher.warmUp(for: mode)
                    case .spaceBegan: manager?.spaceSwipe(.began)
                    case .spaceLifted: manager?.spaceSwipe(.ended)
                    case .mission(let isUp): manager?.missionControlSwiped(isUp: isUp)
                    case .began(.sideways, let latency): switcher.swipeBegan(latency: latency)
                    case .began(.upward, _): modules.swipeBegan()
                    case .moved(let travel):
                        switcher.swipeMoved(travel: travel)
                        modules.swipeMoved(travel: travel)
                    case .ended(let cancelled):
                        switcher.swipeEnded(cancelled: cancelled)
                        modules.swipeEnded(cancelled: cancelled)
                    }
                }
            }
        }
        follow()
        switcherObserver = observeChanges { [settings = switcher.settings] in
            _ = (settings.isOn, settings.swipeFingers, settings.moduleSwitcherOn, settings.moduleFingers)
        } onChange: { follow() }
    }

    /// The module switcher: the chosen modules, opened like their shortcut (spec QS-6, QS-10).
    private func startModuleSwitcher(_ manager: NotchManager) {
        let modules = services.switcher.modules
        let shortcuts = services.shortcuts
        let settings = services.settings
        modules.settings.seedModuleRow(settings.activeFeatures.filter { shortcuts.shortcuts[$0] != nil })
        // The chosen modules in the row's order, those that are off too (spec QS-15); a merged
        // module stands on its host's tab (spec MG-9).
        modules.candidates = { [weak modules] in
            modules?.settings.moduleRow.filter { !settings.isMerged($0) || settings.isSwitchedOn($0) } ?? []
        }
        modules.present = { [weak manager] shown in manager?.showModuleSwitcher(shown) }
        // Opened from the swipe-up row: its Pin holds without a shortcut too (spec SC-17).
        modules.open = { [weak manager] in manager?.openFromModuleSwitcher($0, pinned: shortcuts.pins($0)) }
        modules.onStep = { Haptics.perform(.featureSwitch, settings: settings) }
    }

    /// "New Wingmate Note" in the Services menu (spec J-13).
    /// Focus stays while the pointer is on the notch (spec F-19); Spencer's layouts follow the
    /// displays (spec SL-3, SL-4).
    private func startWatchingNotch(_ manager: NotchManager) {
        focusFollowsMouse.isOverNotch = { [weak manager] in manager?.holdsPointer() ?? false }
        if !AppInfo.isDevWindow { SpencerService.shared.start(notices: services.notices) }
    }

    private func offerTextService(_ manager: NotchManager) {
        let provider = TextServiceProvider { [weak self, weak manager] text in
            self?.services.notes.addToScratchpad(text)
            manager?.open(.notes, pinned: true)
        }
        textService = provider
        NSApp.servicesProvider = provider
        NSUpdateDynamicServices()
    }

    /// wingmate:// links, e.g. from Claude Code's Stop hook (spec CN-2).
    func application(_ application: NSApplication, open urls: [URL]) {
        guard !AppInfo.isRunningTests else { return }
        guard !AppInfo.isUITesting else { return }
        urls.forEach(services.notices.handle)
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        // The Dev build's Dock icon brings its window forward (spec U-18).
        if AppInfo.isDevWindow {
            DevNotchWindow.shared.makeKeyAndOrderFront(nil)
            NSApp.activate()
            return false
        }
        // Launching the app again (e.g. from Finder) opens Settings, since there is no Dock icon.
        settingsWindow.show()
        return false
    }
}

extension AppDelegate {
    /// Batteries, music, the stats and screenshots, with their own notifications.
    private func startDeviceAndMediaModules() {
        downloadWatcher.start()
        downloadProgress.start()
        services.battery.onCharged = { [notifications] device in
            notifications.present(
                title: "\(device.name) is charged", body: "100%", appIdentifier: AppInfo.bundleIdentifier, kind: .batteries
            )
        }
        services.battery.start()
        services.music.start()
        services.stats.notify = { [notifications] title, body in
            notifications.present(title: title, body: body, appIdentifier: AppInfo.bundleIdentifier, kind: .swap)
        }
        services.stats.isAlertOff = { [notifications] alert in
            switch alert {
            case .memory: !notifications.preferences.isOn(.memory)
            case .swap: !notifications.preferences.isOn(.swap)
            case .disk, .heat: !notifications.preferences.isOn(.system)
            }
        }
        services.stats.start()
        if !AppInfo.isDevWindow { services.screenshots.start() }
    }
}

extension AppDelegate {
    /// The Tools, their shortcuts, the HUD announcements and the weather (spec TM-1, QT-4, HA-1, WX-1).
    func startToolsAndWeather() {
        ToolsService.shared.start(settings: settings, notices: services.notices)
        TerminalStore.shared.notices = services.notices
        TeamsService.shared.start(hud: services.hud)
        QuickToggleService.shared.start()
        let announcer = HUDAnnouncer(hud: services.hud)
        announcer.start()
        self.announcer = announcer
        let toggleHotkeys = ToggleHotkeys(settings: .shared) { [weak announcer] toggle, isOn in
            announcer?.toggled(toggle, isOn: isOn)
        }
        toggleHotkeys.start()
        self.toggleHotkeys = toggleHotkeys
        WeatherService.shared.openMyDay = { [weak self] in self?.notchManager?.openMyDay() ?? false }
        WeatherService.shared.start(settings: settings)
    }
}

extension AppDelegate {
    /// A Google Chat reply that went out in the background but never showed up (spec GW-31).
    func showsReplyProblems(_ chatWeb: GoogleChatWebService, in notices: NoticeService) {
        chatWeb.onReplyProblem = { problem in
            notices.show(StickyNotice(
                title: "Google Chat", detail: problem, date: Date(), symbol: "exclamationmark.bubble.fill", sourceName: "Google Chat"
            ))
        }
    }
}

extension AppDelegate {
    fileprivate func startScreenshots(_ manager: NotchManager) {
        services.screenshots.openEditor = { [weak manager] url in manager?.openScreenshotEditor(url) }
        services.screenshots.announce = { [notices = services.notices] in notices.show($0) }
        ExtraServices.start(notices: services.notices)
        // The tray's Screenshots tab follows the tool (spec SH-11).
        let screenshotSettings = services.screenshots.settings
        services.tray.showsScreenshots = screenshotSettings.isOn
        screenshotObserver = observeChanges { _ = screenshotSettings.isOn } onChange: { [tray = services.tray] in
            tray.showsScreenshots = screenshotSettings.isOn
        }
    }
}

// MARK: - Onboarding

extension AppDelegate {
    /// The first-launch tour (spec OB-1, OB-5) and What's new after an update (spec WN-1).
    func startOnboarding(_ manager: NotchManager) {
        let onboarding = OnboardingController(
            settings: settings, switcher: services.switcher.settings,
            notchModels: { [weak manager] in manager?.notchModels ?? [] },
            collapseNotches: { [weak manager] in manager?.collapseAll() },
            closeSettings: { [weak self] in self?.settingsWindow.close() },
            present: { [weak manager] in manager?.showTour($0) }
        )
        onboarding.startIfNeeded()
        // After an update: what arrived since the last version, from a notice under the notch (spec WN-6).
        let notifications = services.notifications
        WhatsNewAnnouncer.showIfNeeded(settings: settings, notices: services.notices) {
            notifications.preferences.level(.updates) == .popUp
        }
        RenameWelcome.showIfNeeded(notifications: notifications, settings: settings)
    }
}
