import AppKit
import AVFoundation
import SwiftUI

// MARK: - The sound bar before a recording (spec SH-36…SH-40)

extension ScreenshotService {
    /// Shows the sound bar for a recording mode; its switches start from the settings (spec SH-37).
    func askAboutSound(_ mode: CaptureMode) {
        audioPrompt = RecordingPrompt(mode: mode, sound: RecordingSound(
            systemAudio: settings.recordsSystemAudio,
            microphone: settings.recordsMicrophone && MicrophoneAccess.status == .allowed
        ))
        registerPromptKeys()
        // A click in another app cancels it, so S and M are not kept from that app (spec SH-36).
        promptClicks = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
            MainActor.assumeIsolated { self?.cancelPrompt() }
        }
        DiagnosticsLog.append("screenshots", "sound bar for \(mode.rawValue)")
    }

    func toggleSystemAudio() {
        audioPrompt?.sound.systemAudio.toggle()
    }

    /// Asks for the microphone the first time; without it, opens the privacy settings (spec SH-39).
    func toggleMicrophone() {
        guard audioPrompt != nil else { return }
        switch MicrophoneAccess.status {
        case .allowed:
            audioPrompt?.sound.microphone.toggle()
        case .notAsked:
            AVCaptureDevice.requestAccess(for: .audio) { @Sendable granted in
                Task { @MainActor [weak self] in
                    guard granted else { return }
                    self?.audioPrompt?.sound.microphone = true
                }
            }
        case .denied:
            MicrophoneAccess.openSettings()
        }
    }

    func confirmPrompt() {
        guard let prompt = audioPrompt else { return }
        closePrompt()
        run(prompt.mode, sound: prompt.sound)
    }

    func cancelPrompt() {
        guard audioPrompt != nil else { return }
        closePrompt()
    }

    private func closePrompt() {
        unregisterPromptKeys()
        if let promptClicks { NSEvent.removeMonitor(promptClicks) }
        promptClicks = nil
        withAnimation(Motion.quick) { audioPrompt = nil }
    }
}

/// Whether Wingmate may use the microphone (spec SH-39).
enum MicrophoneAccess {
    enum Status { case allowed, notAsked, denied }

    static var status: Status {
        switch AVCaptureDevice.authorizationStatus(for: .audio) {
        case .authorized: .allowed
        case .notDetermined: .notAsked
        default: .denied
        }
    }

    static func openSettings() {
        guard let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Microphone") else { return }
        NSWorkspace.shared.open(url)
    }
}

extension CaptureMode {
    /// The modes that make a video (spec SH-5, SH-13).
    var isRecording: Bool { self == .recording || self == .areaRecording }
}
