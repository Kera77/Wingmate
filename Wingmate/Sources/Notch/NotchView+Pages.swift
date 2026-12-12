import SwiftUI

/// The content of each feature in the open panel.
extension NotchView {
    /// The pages side by side: a merged module's tab right after its host, any other unlisted one at the end
    /// (spec MU-8, MG-2).
    static func pages(listed: [FeatureID], current: FeatureID, host: FeatureID) -> [FeatureID] {
        guard !listed.contains(current) else { return listed }
        guard host != current, let index = listed.firstIndex(of: host) else { return listed + [current] }
        var pages = listed
        pages[index] = current
        return pages
    }

    /// A module, under the tabs of a merged module (spec MG-2).
    @ViewBuilder
    func page(for feature: FeatureID) -> some View {
        if feature == .stats && model.showsCleaner || feature == .music && model.showsMixer {
            // The Cleaner covers the System's tabs too (spec TT-8).
            modulePage(for: feature)
        } else if let tabs = settings.mergedTabs(for: feature), tabs[0] == .claudeChat {
            // The AI module's header has room for the tabs, beside its buttons on the right.
            modulePage(for: feature)
                .environment(\.mergedTabs, MergedTabs(tabs: tabs, selected: feature) { tab in model.pickTab(tab) })
                .tabContent(feature)
        } else if let tabs = settings.mergedTabs(for: feature) {
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    CapsulePicker(
                        items: tabs,
                        selection: Binding(get: { feature }, set: { tab in model.pickTab(tab) }),
                        title: \.tabTitle
                    )
                    Spacer(minLength: 8)
                    // The System's Options beside its tabs, no header row of its own (spec SY-13).
                    if feature == .stats { StatsOptionsMenu(options: stats.options) }
                    // The full calendar button in line with the Calendar | Weather tabs (spec K-29).
                    if feature == .calendar, !model.isLarge, calendar.access == .granted {
                        BookTimeButton(service: calendar)
                        CalendarIconButton(symbol: "arrow.up.left.and.arrow.down.right", help: "Full calendar") {
                            withAnimation(NotchController.animation) { model.setCalendarLarge(true) }
                        }
                    }
                }
                modulePage(for: feature)
                    .environment(\.calendarExpandInHeader, feature == .calendar)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    // A merged module's tabs slide like the Notifications' (spec D-29).
                    .tabContent(feature)
            }
        } else {
            modulePage(for: feature)
        }
    }

    @ViewBuilder
    private func modulePage(for feature: FeatureID) -> some View {
        switch feature {
        case .home:
            HomeFeatureView(
                tiles: .shared, services: homeTileServices,
                isActive: model.isExpanded && !model.isPreview && model.currentFeature == .home && model.tileOpening == nil,
                arrange: HomeArrangeActions(
                    isArranging: model.isArrangingHome, isDrawerOpen: model.isTileDrawerOpen,
                    drawerHeight: model.tileDrawerHeight, order: model.settings.featureOrder,
                    start: { [model] drawer in withAnimation(NotchController.animation) { model.startArranging(drawer: drawer) } },
                    stop: { [model] in withAnimation(NotchController.animation) { model.stopArranging() } },
                    setDrawer: { [model] open in withAnimation(NotchController.animation) { model.setTileDrawerOpen(open) } }
                ),
                open: { [model] tile, part, anchor in
                    withAnimation(Motion.spring) { model.openTile(tile, part: part, anchor: anchor) }
                }
            )
        case .calendar:
            CalendarFeatureView(service: calendar, model: model)
        case .notifications:
            NotificationsTabsView(
                service: notifications, beeper: beeper, mail: notifications.mail, tab: $model.notificationsTab,
                isActive: model.isExpanded && model.currentFeature == .notifications,
                googleChatUnread: badges.googleChatUnread,
                onHoverTabs: { [model] in model.isOverNotificationsTabs = $0 }
            )
        case .calculator:
            CalculatorFeatureView(
                store: calculator, isActive: model.isExpanded && !model.isPreview && model.currentFeature == .calculator
            )
        case .notes:
            NotesFeatureView(store: notes, isActive: model.isExpanded && model.currentFeature == .notes, model: model)
        case .reminders:
            RemindersFeatureView(store: reminders, isActive: model.isExpanded && model.currentFeature == .reminders)
        case .claudeUsage:
            ClaudeUsageFeatureView(service: claudeUsage, isActive: model.isExpanded && model.currentFeature == .claudeUsage)
        case .claudeChat:
            ClaudeChatFeatureView(service: chat, isActive: model.isExpanded && model.currentFeature == .claudeChat)
        case .battery:
            BatteryFeatureView(service: battery, isActive: model.isExpanded && model.currentFeature == .battery)
        case .clipboard, .tray, .music, .stats, .terminal, .tools, .weather, .claudeSessions, .appleShortcuts, .myDay:
            morePage(for: feature)
        }
    }

    /// The small Tray, or its browser on the large panel (spec FT-36).
    @ViewBuilder private var trayPage: some View {
        if model.isLarge {
            TrayBrowserView(
                store: tray, edit: editScreenshot, collapse: { setTrayLarge(false) },
                panelWidth: model.openSize.width - 2 * model.traySideWidth
            )
        } else {
            TrayFeatureView(store: tray, edit: editScreenshot, airDrop: sendWithAirDrop) { setTrayLarge(true) }
        }
    }

    /// Settings › Modules, the Terminal's row open on its saved commands (spec TE-14).
    private func editTerminalCommands() {
        let defaults = UserDefaults.standard
        var open = Set((defaults.string(forKey: "settings.openModules") ?? "").split(separator: ",").map(String.init))
        open.insert(FeatureID.terminal.rawValue)
        defaults.set(open.sorted().joined(separator: ","), forKey: "settings.openModules")
        defaults.set(SettingsTab.features.rawValue, forKey: "settingsLastTab")
        if !model.isShowingSettings { toggleSettings() }
    }

    private func setTrayLarge(_ large: Bool) {
        withAnimation(NotchController.animation) { model.setTrayLarge(large) }
    }

    @ViewBuilder
    private func morePage(for feature: FeatureID) -> some View {
        switch feature {
        case .clipboard:
            ClipboardFeatureView(store: clipboard, close: closeNotifications)
        case .tray:
            trayPage
        case .claudeSessions:
            ClaudeSessionsView(service: notices.sessions, open: openClaudeSession)
        case .music:
            musicPage
        case .stats where model.showsCleaner:
            // The Cleaner in place of the Stats (spec TT-8).
            CleanerView(
                service: .shared, isActive: model.isExpanded && !model.isPreview && model.currentFeature == .stats,
                // ‹ Stats only when it was opened from the Stats (spec TT-33).
                back: model.cleanerFromStats ? { [model] in withAnimation(Motion.spring) { model.closeCleaner() } } : nil
            )
        case .stats:
            StatsFeatureView(
                service: stats, isActive: model.isExpanded && !model.isPreview && model.currentFeature == .stats,
                showsOptions: settings.mergedTabs(for: .stats) == nil,
                devices: battery.devices.filter { $0.kind != .mac }
            )
        case .tools:
            ToolsFeatureView(isActive: model.isExpanded && !model.isPreview && model.currentFeature == .tools)
        case .weather:
            WeatherFeatureView(isActive: model.isExpanded && model.currentFeature == .weather)
        case .terminal:
            TerminalFeatureView(
                store: .shared,
                isActive: model.isExpanded && !model.isPreview && !model.isShowingNotifications && model.currentFeature == .terminal,
                canExplain: settings.isEnabled(.claudeChat),
                explain: { [model, chat] prompt in
                    // The failure's explanation in a new AI chat (spec TE-17).
                    withAnimation(NotchController.animation) { model.select(.claudeChat, exact: true) }
                    chat.newChat()
                    chat.draft = prompt
                    chat.send()
                },
                relayout: { [model] in withAnimation(NotchController.animation) { model.updateLarge() } },
                editCommands: editTerminalCommands
            )
        default:
            otherPage(for: feature)
        }
    }

    /// The player and Mixer, or only the Mixer from its tile (spec AV-1, QT-20).
    @ViewBuilder private var musicPage: some View {
        if model.showsMixer, #available(macOS 14.2, *) {
            MixerList(compact: false).padding(.horizontal, 14).padding(.top, 6)
        } else {
            MusicModuleView(service: music, isActive: model.isExpanded && model.currentFeature == .music)
        }
    }

    /// The settings, in the notch and in the tour's Full setup (spec OB-40).
    var settingsView: SettingsView {
        SettingsView(
            settings: settings, calendar: calendar, notifications: notifications,
            badges: badges, shortcuts: shortcuts, updates: updates, clipboard: clipboard, tray: tray, beeper: beeper,
            devices: devices, chat: chat, tasks: tasks, switcher: switcher?.settings,
            screenshots: screenshots.settings, battery: battery, claudeUsage: claudeUsage
        )
    }

    /// The clipboard's items while its shortcut is held, or the drop zone (spec CB-3, FT-1).
    @ViewBuilder var overlayPage: some View {
        if model.showsTour, let tour = OnboardingController.shared {
            OnboardingView(
                controller: tour, model: tour.model, settingsHost: settingsView,
                notchHeight: geometry.notchSize.height, maxHeight: geometry.maxModuleSize.height
            )
        } else if !model.whatsNew.isEmpty {
            WhatsNewPage(releases: model.whatsNew, notchHeight: geometry.notchSize.height, done: doneWhatsNew)
        } else if let editor = model.editor {
            ScreenshotEditorView(
                editor: editor, settings: screenshots.settings, notchHeight: geometry.notchSize.height, close: closeScreenshotEditor
            )
        } else if model.showsModuleSwitcher, let switcher {
            ModuleSwitcherView(switcher: switcher.modules, notchHeight: geometry.notchSize.height, width: model.openSize.width)
        } else if model.isShowingSwitcher, let switcher {
            SwitcherView(
                switcher: switcher, settings: switcher.settings, notchHeight: geometry.notchSize.height,
                width: model.openSize.width
            )
        } else if model.isShowingClipboardPicker {
            ClipboardPickerView(picker: clipboardPicker, store: clipboard, notchHeight: geometry.notchSize.height)
        } else if model.isPreview {
            // Files dropped on the wings: tray left, AirDrop right (spec PV-14).
            WingsDropView(notchWidth: geometry.notchSize.width, keep: keepInTray, airDrop: sendWithAirDrop)
        } else {
            TrayDropZoneView(notchHeight: geometry.notchSize.height, keep: keepInTray, airDrop: sendWithAirDrop)
        }
    }

    /// A new notification under the closed notch: the name, or its messages too (spec E-3, E-22);
    /// in Wings mode beside the notch (spec PV-13).
    @ViewBuilder func peekView(_ notification: AppNotification, width: CGFloat) -> some View {
        let peekSize = notifications.peekSize(in: geometry)
        if settings.noticesBeside {
            wingsPeekView(.notification(notification))
        } else {
            standardPeek(notification, width: width, size: peekSize)
        }
    }

    private func standardPeek(_ notification: AppNotification, width: CGFloat, size peekSize: CGSize) -> some View {
        let second = notifications.peekSecondRow
        let top = notifications.topPeekSize(in: geometry)
        // The row under it counts as shown: "+N" counts only the others (spec E-28).
        let shown = second.map { if case .notification = $0 { 2 } else { 1 } } ?? 1
        return VStack(spacing: 0) {
            NotificationPeekView(
                app: notifications.catalog.app(for: notification.appIdentifier),
                content: notifications.content(for: notification),
                notchHeight: geometry.notchSize.height,
                newCount: max(notifications.unseen.count - (shown - 1), 1),
                messages: notifications.peekShowsMessage(notification) ? notifications.peekTexts(for: notification) : [],
                lines: notifications.preferences.peekLines
            )
            .frame(height: top.height)
            if let second {
                PeekSecondRowView(row: second, app: secondApp(second), content: secondContent(second))
                    .frame(height: NotificationService.secondRowHeight)
                    .transition(.dropReveal)
            }
        }
        .frame(width: max(width, peekSize.width), height: peekSize.height, alignment: .top)
    }

    private func secondApp(_ row: PeekSecondRow) -> NotificationApp? {
        guard case .notification(let item) = row else { return nil }
        return notifications.catalog.app(for: item.appIdentifier)
    }

    private func secondContent(_ row: PeekSecondRow) -> NotificationContent? {
        guard case .notification(let item) = row else { return nil }
        return notifications.content(for: item)
    }
}

extension NotchView {
    /// All features sit side by side and the row slides (spec S-5): switching to the next feature
    /// moves the current one out to the left while the new one comes in from the right, and
    /// the other way round.
    var featureContent: some View {
        // A module left out of the list (e.g. Music opened from its cover) comes after the others (spec MU-8).
        let listed = settings.listedFeatures
        let features = Self.pages(listed: listed, current: model.currentFeature, host: settings.hostFeature(of: model.currentFeature))
        let index = features.firstIndex(of: model.currentFeature) ?? 0
        // While a swipe passes, the pages stay built around where it started (spec M-20).
        let center = model.liveCenter.flatMap { features.firstIndex(of: $0) } ?? index
        let pageWidth = model.openSize.width
        return HStack(spacing: 0) {
            // Keyed by the host: a merged module's tab is replaced in place, sliding (spec D-29).
            ForEach(Array(features.map { (settings.hostFeature(of: $0), $0) }.enumerated()), id: \.element.0) { position, entry in
                let feature = entry.1
                // Only the module shown and its neighbours (for the swipe) are built (spec N-16).
                if abs(position - center) <= (model.reveal.buildsNeighbours ? 1 : 0) {
                    page(for: feature)
                        .environment(\.openCleaner, cleanerOpener)
                        .padding(.horizontal, 20)
                        .padding(.bottom, 12)
                        .frame(width: pageWidth)
                        // A module taller than its room is cut here, the top row stays (spec N-26).
                        .frame(minHeight: 0, maxHeight: .infinity)
                        .allowsHitTesting(feature == model.currentFeature)
                        // The leaving module fades out as the new one fades in, not while swiping (spec D-48).
                        .opacity(model.liveCenter == nil && feature != model.currentFeature ? 0 : 1)
                } else if model.liveCenter != nil {
                    // Passed over by a swipe: its last look, not the module itself (spec M-20).
                    PassingPage(feature: feature, snapshot: model.passing.snapshots[feature])
                        .frame(width: pageWidth)
                        .frame(minHeight: 0, maxHeight: .infinity)
                        .allowsHitTesting(false)
                } else {
                    Color.clear.frame(width: pageWidth)
                }
            }
        }
        .frame(width: pageWidth, alignment: .leading)
        .offset(x: -CGFloat(index) * pageWidth)
        .clipped()
    }
}

extension NotchView {
    /// Sent here by a Wingmate Help answer: the way back above the module (spec AI-38).
    /// Never taller than its room, so it cannot push the top row up (spec N-26).
    var pagesWithHelpChip: some View {
        VStack(alignment: .leading, spacing: 4) {
            if HelpReturn.shared.link == .module(model.currentFeature) {
                HelpBackChip()
                    .padding(.horizontal, 20)
                    .transition(.opacity)
            }
            pagesOrTile
                .frame(maxWidth: .infinity, minHeight: 0, maxHeight: .infinity)
        }
    }

    /// The pages, or the module opened from a Home tile, grown from the tile (spec HT-11, HT-13).
    @ViewBuilder var pagesOrTile: some View {
        if let opening = model.tileOpening {
            VStack(alignment: .leading, spacing: 4) {
                Button {
                    DiagnosticsLog.append("home", "back to Home: button")
                    model.backToHomeAnimated()
                } label: {
                    Label("Home", systemImage: "chevron.left")
                        .font(.notch(size: 11, weight: .medium))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(Capsule().fill(Theme.fill))
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .foregroundStyle(.white)
                .help("Back to the Home")
                page(for: model.currentFeature)
                    .environment(\.openCleaner, cleanerOpener)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 12)
            .frame(maxWidth: .infinity, minHeight: 0, maxHeight: .infinity, alignment: .topLeading)
            .transition(.scale(scale: 0.2, anchor: opening.anchor).combined(with: .opacity))
        } else {
            featureContent
                // A jump past the neighbours cross-fades: no glimpse of the old module sliding away (spec S-8).
                .id(model.pageJumps)
                .transition(.opacity)
        }
    }
}

extension NotchView {
    /// The Clean buttons of the Stats' Disk card and the disk tiles (spec TT-8, TT-10).
    var cleanerOpener: @MainActor @Sendable (HomeTile?) -> Void {
        { [model] tile in withAnimation(Motion.spring) { model.openCleaner(from: tile, fromStats: true) } }
    }

    /// The services the Home's tiles read (spec HT-7).
    var homeTileServices: HomeTileServices {
        HomeTileServices(
            calendar: calendar, stats: stats, notifications: notifications, badges: badges, reminders: reminders,
            notes: notes, calculator: calculator, usage: claudeUsage, chat: chat, sessions: notices.sessions,
            battery: battery, clipboard: clipboard,
            tray: tray, music: music
        )
    }
}

extension NotchView {
    /// The modules morePage leaves: My Day and Shortcuts (spec MD-1, AK-1).
    @ViewBuilder func otherPage(for feature: FeatureID) -> some View {
        if feature == .myDay {
            MyDayView(calendar: calendar, reminders: reminders, open: openModule)
        } else {
            appleShortcutsPage
        }
    }

    private var appleShortcutsPage: some View {
        AppleShortcutsFeatureView(
            store: .shared, isActive: model.isExpanded && !model.isPreview && model.currentFeature == .appleShortcuts,
            close: collapsePanel
        )
    }
}
