import AppKit
import Carbon.HIToolbox
import SwiftUI

/// A shot or recording that was just made: shown under the notch for a moment (spec SH-6).
struct ScreenshotShot: Identifiable, Equatable {
    let id = UUID()
    let url: URL
    let thumbnail: NSImage?
    let isVideo: Bool
}

/// What goes on a recording besides the picture (spec SH-5, SH-36).
struct RecordingSound: Equatable, Sendable {
    var systemAudio: Bool
    var microphone: Bool
}

/// A recording under way: since when, and with which sound (spec SH-5c, SH-38).
struct ScreenRecordingState: Equatable, Sendable {
    let since: Date
    let sound: RecordingSound
}

/// The sound bar before a recording starts (spec SH-36): the chosen mode and the sound for
/// this one recording only (spec SH-37).
struct RecordingPrompt: Equatable, Sendable {
    let mode: CaptureMode
    var sound: RecordingSound
}

/// The screenshot tool (spec SH-1…SH-12): the shortcut steps through the modes while its
/// modifiers are held, letting go takes the picture; it is saved, copied and announced.
@MainActor
@Observable
final class ScreenshotService {
    /// The mode chosen while the modifiers are held, once the bar shows (spec SH-1, SH-14).
    private(set) var choosing: CaptureMode?
    /// The mode chosen, shown or not yet (spec SH-14).
    @ObservationIgnored private var chosen: CaptureMode?
    @ObservationIgnored private var chooserTimer: Timer?
    private(set) var peek: ScreenshotShot?
    private(set) var recording: ScreenRecordingState?
    /// The sound bar shows under the notch (spec SH-36).
    var audioPrompt: RecordingPrompt?
    @ObservationIgnored var promptKeys: [EventHotKeyRef] = []
    @ObservationIgnored var promptClicks: Any?
    @ObservationIgnored private var areaFrame: NSWindow?
    /// Tells the notch to open the editor for a file (spec SH-7, SH-11).
    @ObservationIgnored var openEditor: (URL) -> Void = { _ in }
    /// Text, QR and colour results drop down under the notch (spec SH-44…SH-46).
    @ObservationIgnored var announce: (StickyNotice) -> Void = { _ in }

    let settings: ScreenshotSettings
    let recorder = ScreenRecorder()
    @ObservationIgnored private var scrolling: ScrollCapture?
    @ObservationIgnored private var isBusy = false
    @ObservationIgnored private var handler: EventHandlerRef?
    @ObservationIgnored private var hotKeys: [EventHotKeyRef] = []
    @ObservationIgnored private var escapeKeys: [EventHotKeyRef] = []
    @ObservationIgnored private var releaseTimer: Timer?
    @ObservationIgnored private var peekTask: Task<Void, Never>?
    @ObservationIgnored private var observer: ChangeObservation?
    @ObservationIgnored private var registered: KeyShortcut??

    private static let signature: OSType = 0x4459_5353 // "DYSS"
    private static let peekDuration: Duration = .seconds(5)

    init(settings: ScreenshotSettings) {
        self.settings = settings
    }

    func start() {
        installHandler()
        observer = observeChanges { [settings] in _ = (settings.isOn, settings.shortcut) } onChange: { [weak self] in
            self?.registerShortcut()
        }
        registerShortcut()
    }

    // MARK: - Choosing (spec SH-1)

    /// The next mode after `current` in `modes`, round and round.
    nonisolated static func next(after current: CaptureMode?, in modes: [CaptureMode]) -> CaptureMode? {
        guard !modes.isEmpty else { return nil }
        guard let current, let index = modes.firstIndex(of: current) else { return modes[0] }
        return modes[(index + 1) % modes.count]
    }

    private func pressed() {
        // The shortcut again starts the recording the sound bar is asking about (spec SH-36).
        if audioPrompt != nil {
            confirmPrompt()
            return
        }
        if recorder.isRecording {
            stopRecording()
            return
        }
        if let scrolling {
            scrolling.finish()
            return
        }
        guard !isBusy else { return }
        let first = chosen == nil
        chosen = Self.next(after: chosen, in: settings.modes)
        if first {
            watchRelease()
            showChooserLater()
        } else {
            // Stepping on: the bar shows at once (spec SH-14).
            showChooser()
        }
    }

    /// The bar pops up only if the modifiers stay down a moment; a quick press just takes the
    /// first mode (spec SH-14).
    private func showChooserLater() {
        let delay = settings.chooserDelay
        guard delay > 0 else { return showChooser() }
        let timer = Timer(timeInterval: delay, repeats: false) { [weak self] _ in
            MainActor.assumeIsolated { self?.showChooser() }
        }
        RunLoop.main.add(timer, forMode: .common)
        chooserTimer = timer
    }

    private func showChooser() {
        chooserTimer?.invalidate()
        chooserTimer = nil
        guard let chosen else { return }
        choosing = chosen
    }

    private func watchRelease() {
        registerEscape()
        let timer = Timer(timeInterval: 0.03, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.checkRelease() }
        }
        RunLoop.main.add(timer, forMode: .common)
        releaseTimer = timer
    }

    private func checkRelease() {
        guard !KeyShortcut.modifiersHeld(settings.shortcut?.modifiers ?? 0) else { return }
        let mode = chosen
        // A recording asks about its sound first, the chosen mode floats up (spec SH-36, SH-40).
        if let mode, mode.isRecording, settings.asksAboutSound, !isBusy, ScreenCapture.isAllowed {
            withAnimation(Motion.spring) {
                endChoosing()
                askAboutSound(mode)
            }
            return
        }
        endChoosing()
        if let mode { run(mode) }
    }

    private func endChoosing() {
        releaseTimer?.invalidate()
        releaseTimer = nil
        unregisterEscape()
        chooserTimer?.invalidate()
        chooserTimer = nil
        chosen = nil
        choosing = nil
    }

    // MARK: - Taking the picture (spec SH-2…SH-5)

    /// - Parameter sound: chosen on the sound bar; nil: as in the settings (spec SH-37, SH-40).
    func run(_ mode: CaptureMode, sound: RecordingSound? = nil) {
        guard !isBusy else { return }
        guard ScreenCapture.isAllowed else {
            ScreenCapture.requestAccess()
            DiagnosticsLog.append("screenshots", "no Screen Recording permission")
            return
        }
        isBusy = true
        Task { [weak self] in
            await self?.perform(mode, sound: sound)
            self?.isBusy = false
        }
    }

    private func perform(_ mode: CaptureMode, sound: RecordingSound?) async {
        let screen = ScreenCapture.screen(at: NSEvent.mouseLocation)
        switch mode {
        case .area, .scrolling, .areaRecording:
            await performArea(mode, sound: sound)
        case .window:
            guard case let .window(id, _) = await SelectionOverlay.run(.window) else { return }
            try? await Task.sleep(for: .milliseconds(120))
            finish(await ScreenCapture.captureWindow(id))
        case .screen:
            guard let screen else { return }
            finish(await ScreenCapture.captureScreen(screen))
        case .recording:
            guard let screen else { return }
            await startRecording(on: screen, sound: sound)
        case .text, .qrCode, .color, .watch:
            await performTool(mode)
        }
    }

    /// The modes that start by picking an area (spec SH-2, SH-4, SH-13).
    private func performArea(_ mode: CaptureMode, sound: RecordingSound?) async {
        guard case let .area(rect, picked) = await SelectionOverlay.run(.area) else { return }
        // Let the overlay leave the screen first.
        try? await Task.sleep(for: .milliseconds(120))
        switch mode {
        case .scrolling:
            let capture = ScrollCapture(rect: rect, screen: picked)
            scrolling = capture
            finish(await capture.run())
            scrolling = nil
        case .areaRecording:
            // Only the picked area goes on the video (spec SH-13).
            await startRecording(on: picked, area: rect, sound: sound)
        default:
            finish(await ScreenCapture.capture(rect, on: picked))
        }
    }

    private func finish(_ image: CGImage?) {
        guard let image else { return }
        let url = ScreenshotFiles.newURL(prefix: "Screenshot", ext: "png")
        let saved = ScreenshotFiles.save(image, to: url)
        ScreenshotFiles.copy(image, file: saved ? url : nil)
        DiagnosticsLog.append("screenshots", "shot \(image.width)×\(image.height) saved=\(saved)")
        guard saved else { return }
        show(ScreenshotShot(url: url, thumbnail: NSImage(cgImage: image, size: .zero), isVideo: false))
    }

    private func show(_ shot: ScreenshotShot) {
        peekTask?.cancel()
        peek = shot
        peekTask = Task { [weak self] in
            // Under the pointer it stays (spec E-36).
            await PeekHover.shared.wait(.screenshot, seconds: Double(Self.peekDuration.components.seconds))
            guard !Task.isCancelled else { return }
            self?.peek = nil
        }
    }

    /// The peek was opened into the editor, or should go.
    func clearPeek() {
        peekTask?.cancel()
        peek = nil
    }

    // MARK: - Recording (spec SH-5)

    private func startRecording(on screen: NSScreen, area: CGRect? = nil, sound: RecordingSound?) async {
        let sound = sound ?? RecordingSound(
            systemAudio: settings.recordsSystemAudio,
            microphone: settings.recordsMicrophone && MicrophoneAccess.status == .allowed
        )
        let started = await recorder.start(
            on: screen, area: area, systemAudio: sound.systemAudio, microphone: sound.microphone
        )
        guard started else { return }
        DiagnosticsLog.append("screenshots", "recording sound=\(sound.systemAudio) mic=\(sound.microphone)")
        recording = ScreenRecordingState(since: Date(), sound: sound)
        if let area { showAreaFrame(area) }
    }

    /// A thin frame just outside the recorded area; Wingmate is left out of the video (spec SH-13).
    private func showAreaFrame(_ area: CGRect) {
        let window = NSWindow(contentRect: area.insetBy(dx: -3, dy: -3), styleMask: .borderless, backing: .buffered, defer: false)
        window.level = .screenSaver
        window.isOpaque = false
        window.backgroundColor = .clear
        window.ignoresMouseEvents = true
        window.sharingType = .none
        window.isReleasedWhenClosed = false
        window.contentView = NSHostingView(rootView: RoundedRectangle(cornerRadius: AppleStyle.corner(3))
            .stroke(Color.red.opacity(0.85), lineWidth: 2))
        window.orderFrontRegardless()
        areaFrame = window
    }

    func stopRecording() {
        guard recorder.isRecording else { return }
        recording = nil
        areaFrame?.orderOut(nil)
        areaFrame = nil
        Task { [weak self] in
            guard let self, let url = await self.recorder.stop() else { return }
            ScreenshotFiles.copyFile(url)
            DiagnosticsLog.append("screenshots", "recording saved")
            self.show(ScreenshotShot(url: url, thumbnail: NSWorkspace.shared.icon(forFile: url.path), isVideo: true))
        }
    }
}

// MARK: - Keys

extension ScreenshotService {
    private enum Action: UInt32 {
        case shortcut = 1, escape, escapePlain
        case promptSound, promptMicrophone, promptRecord, promptCancel
    }

    private func registerShortcut() {
        let wanted = settings.isOn ? settings.shortcut : nil
        guard registered != .some(wanted) else { return }
        hotKeys.forEach { UnregisterEventHotKey($0) }
        hotKeys = []
        registered = .some(wanted)
        guard let wanted else { return }
        hotKeys += register(wanted.keyCode, wanted.modifiers, .shortcut)
    }

    private func registerEscape() {
        escapeKeys += register(UInt32(kVK_Escape), settings.shortcut?.modifiers ?? 0, .escape)
        escapeKeys += register(UInt32(kVK_Escape), 0, .escapePlain)
    }

    private func unregisterEscape() {
        escapeKeys.forEach { UnregisterEventHotKey($0) }
        escapeKeys = []
    }

    /// S, M, Enter and Esc while the sound bar shows (spec SH-36).
    func registerPromptKeys() {
        promptKeys += register(UInt32(kVK_ANSI_S), 0, .promptSound)
        promptKeys += register(UInt32(kVK_ANSI_M), 0, .promptMicrophone)
        promptKeys += register(UInt32(kVK_Return), 0, .promptRecord)
        promptKeys += register(UInt32(kVK_ANSI_KeypadEnter), 0, .promptRecord)
        promptKeys += register(UInt32(kVK_Escape), 0, .promptCancel)
    }

    func unregisterPromptKeys() {
        promptKeys.forEach { UnregisterEventHotKey($0) }
        promptKeys = []
    }

    private func fired(_ raw: UInt32) {
        switch Action(rawValue: raw) {
        case .shortcut: pressed()
        case .escape, .escapePlain: endChoosing()
        case .promptSound: toggleSystemAudio()
        case .promptMicrophone: toggleMicrophone()
        case .promptRecord: confirmPrompt()
        case .promptCancel: cancelPrompt()
        case nil: break
        }
    }

    private func register(_ keyCode: UInt32, _ modifiers: UInt32, _ action: Action) -> [EventHotKeyRef] {
        var reference: EventHotKeyRef?
        let id = EventHotKeyID(signature: Self.signature, id: action.rawValue)
        let status = RegisterEventHotKey(keyCode, modifiers, id, GetApplicationEventTarget(), 0, &reference)
        guard status == noErr, let reference else {
            DiagnosticsLog.append("shortcuts", "screenshot key \(action) not registered (\(status))")
            return []
        }
        return [reference]
    }

    private func installHandler() {
        guard handler == nil else { return }
        let callback: EventHandlerUPP = { _, event, userData in
            guard let event, let userData else { return OSStatus(eventNotHandledErr) }
            var hotKey = EventHotKeyID()
            let status = GetEventParameter(
                event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID), nil,
                MemoryLayout<EventHotKeyID>.size, nil, &hotKey
            )
            guard status == noErr, hotKey.signature == ScreenshotService.signature else { return OSStatus(eventNotHandledErr) }
            let service = Unmanaged<ScreenshotService>.fromOpaque(userData).takeUnretainedValue()
            let raw = hotKey.id
            MainActor.assumeIsolated { service.fired(raw) }
            return noErr
        }
        var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), callback, 1, &spec, Unmanaged.passUnretained(self).toOpaque(), &handler)
    }
}
