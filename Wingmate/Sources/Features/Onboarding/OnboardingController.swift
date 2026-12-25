import AppKit
import ServiceManagement
import SwiftUI

/// What the tour view shows; the controller moves it along (spec OB-9).
@MainActor
@Observable
final class OnboardingModel {
    var mode = OnboardingMode.quick
    var index = 0
    var hasSwitcher = true
    var pages: [OnboardingPage] { OnboardingPage.list(mode, hasSwitcher: hasSwitcher) }
    var page: OnboardingPage { pages.indices.contains(index) ? pages[index] : .step(.welcome) }
    var isFirst: Bool { index == 0 }
    var isLast: Bool { index >= pages.count - 1 }
    /// Skipped: one line says where to replay it, then it closes (spec OB-3).
    var showsSkipNote = false
    /// The page's measured height under the notch, for the panel's size (spec OB-36).
    var contentHeight: CGFloat = 0
}

/// Runs the first-launch tour in the notch, like What's new (spec OB-1…OB-25, OB-36).
@MainActor
final class OnboardingController {
    /// While the tour runs, nothing pops up by itself (spec OB-11).
    private(set) static var isRunning = false
    /// The other notches stay closed while the tour runs (spec OB-36).
    static var blocksNotch: Bool { isRunning }
    private(set) static var shared: OnboardingController?

    let settings: AppSettings
    let switcher: SwitcherSettings?
    let model = OnboardingModel()
    private let progress: OnboardingProgress
    private let notchModels: () -> [NotchViewModel]
    private let collapseNotches: () -> Void
    private let closeSettings: () -> Void
    /// Shows or hides the tour in the notch (spec OB-36).
    private let present: (Bool) -> Void

    init(
        settings: AppSettings, switcher: SwitcherSettings?,
        notchModels: @escaping () -> [NotchViewModel],
        collapseNotches: @escaping () -> Void, closeSettings: @escaping () -> Void,
        present: @escaping (Bool) -> Void
    ) {
        self.settings = settings
        self.switcher = switcher
        self.progress = OnboardingProgress(defaults: settings.defaults)
        self.notchModels = notchModels
        self.collapseNotches = collapseNotches
        self.closeSettings = closeSettings
        self.present = present
        model.hasSwitcher = switcher != nil
        Self.shared = self
    }

    /// First launch, or a tour left half way (spec OB-1, OB-4); waits for a quiet screen (OB-12).
    func startIfNeeded() {
        guard !progress.isCompleted else { return }
        model.mode = progress.savedMode
        startWhenClear(at: progress.savedIndex)
    }

    /// Settings › General › Replay tour (spec OB-5).
    func replay() {
        progress.reset()
        closeSettings()
        collapseNotches()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { [weak self] in
            MainActor.assumeIsolated {
                self?.model.mode = .quick
                self?.start(at: 0)
            }
        }
    }

    /// The panel takes the page's height (spec OB-36).
    func fit(_ height: CGFloat) {
        guard height > 1, abs(height - model.contentHeight) > 0.5 else { return }
        model.contentHeight = height
    }

    /// Settings › General › End tour: stops the tour and the first-use tips (spec OB-32).
    func end() {
        DiagnosticsLog.append("onboarding", "ended")
        progress.end()
        if Self.isRunning { close() }
    }

    var canEnd: Bool { progress.canEnd(running: Self.isRunning) }

    private func startWhenClear(at step: Int) {
        DispatchQueue.main.asyncAfter(deadline: .now() + 1) { [weak self] in
            MainActor.assumeIsolated {
                guard let self, !Self.isRunning else { return }
                let busy = self.notchModels().contains {
                    $0.isScreenShared || $0.isHiddenForFullScreen || $0.isHiddenForMissionControl
                }
                if busy { self.startWhenClear(at: step) } else { self.start(at: step) }
            }
        }
    }

    private func start(at step: Int) {
        guard !Self.isRunning else { return }
        Self.isRunning = true
        DiagnosticsLog.append("onboarding", "started at \(step)")
        go(to: step)
        present(true)
    }

    // MARK: - Moving along

    func next() {
        guard !model.isLast else { return finish() }
        go(to: model.index + 1)
    }

    /// Welcome › Quick tour or Full setup (spec OB-39).
    func begin(_ mode: OnboardingMode) {
        DiagnosticsLog.append("onboarding", "mode \(mode.rawValue)")
        model.mode = mode
        go(to: 1)
    }

    func back() {
        guard !model.isFirst else { return }
        go(to: model.index - 1)
    }

    func skip() {
        guard Self.isRunning, !model.showsSkipNote else { return }
        DiagnosticsLog.append("onboarding", "skipped at \(model.page)")
        progress.complete()
        model.showsSkipNote = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.2) { [weak self] in
            MainActor.assumeIsolated { self?.close() }
        }
    }

    func finish() {
        DiagnosticsLog.append("onboarding", "finished")
        progress.complete()
        close()
    }

    private func go(to index: Int) {
        let index = min(max(index, 0), model.pages.count - 1)
        withAnimation(Motion.spring) { model.index = index }
        progress.save(index, mode: model.mode)
        DiagnosticsLog.append("onboarding", "page \(model.page)")
    }

    private func close() {
        guard Self.isRunning else { return }
        Self.isRunning = false
        present(false)
        model.showsSkipNote = false
    }

    // MARK: - Settings shown in the tour

    var neededPermissions: [Permission] {
        var permissions: [Permission] = [.accessibility]
        if settings.isEnabled(.notifications) || settings.isEnabled(.screenTime) { permissions.append(.fullDiskAccess) }
        if settings.isEnabled(.calendar) { permissions.append(.calendar) }
        if settings.isEnabled(.reminders) { permissions.append(.reminders) }
        if settings.isEnabled(.battery) { permissions.append(.bluetooth) }
        if settings.callsEnabled { permissions.append(.contacts) }
        return permissions
    }

    static var launchesAtLogin: Bool { SMAppService.mainApp.status == .enabled }

    static func setLaunchAtLogin(_ enabled: Bool) {
        do {
            if enabled { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
        } catch {
            DiagnosticsLog.append("onboarding", "launch at login failed: \(error.localizedDescription)")
        }
    }
}
