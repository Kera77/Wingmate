import AppKit
import ApplicationServices
import AVFoundation
import Contacts
import CoreBluetooth
import CoreLocation
import EventKit

/// The macOS permissions Wingmate uses, in one place (spec C-8).
enum Permission: String, CaseIterable, Identifiable, Sendable {
    /// Set once a tap delivered real sound (spec MU-15, AV-2).
    static let audioHeardKey = "audioCaptureHeard"

    case fullDiskAccess
    case accessibility
    case calendar
    case reminders
    case contacts
    case bluetooth
    case screenRecording
    case audioCapture
    case microphone
    case location

    var id: String { rawValue }

    var title: String {
        switch self {
        case .fullDiskAccess: "Full Disk Access"
        case .accessibility: "Accessibility"
        case .calendar: "Calendars"
        case .reminders: "Reminders"
        case .contacts: "Contacts"
        case .bluetooth: "Bluetooth"
        case .screenRecording: "Screen Recording"
        case .audioCapture: "System Audio Recording"
        case .microphone: "Microphone"
        case .location: "Location"
        }
    }

    /// What it is needed for.
    var purpose: String {
        switch self {
        case .fullDiskAccess: "Notifications, unread mail, Screen Time, notes with bullets or checkboxes"
        case .accessibility: "Volume keys, calls, hiding banners, focus follows mouse, pasting"
        case .calendar: "Meetings in the notch"
        case .reminders: "Reminders module"
        case .contacts: "Caller names and texting back"
        case .bluetooth: "Connected devices"
        case .screenRecording: "Screenshots, window previews, hiding the notch while the screen is shared"
        case .audioCapture: "The Mixer's per-app volume (nothing is recorded)"
        case .microphone: "Your voice in screen recordings, the muted warning in Teams meetings"
        case .location: "The weather where you are"
        }
    }

    var symbol: String {
        switch self {
        case .fullDiskAccess: "externaldrive.fill"
        case .accessibility: "accessibility"
        case .calendar: "calendar"
        case .reminders: "checklist"
        case .contacts: "person.crop.circle"
        case .bluetooth: "dot.radiowaves.left.and.right"
        case .screenRecording: "rectangle.dashed.badge.record"
        case .audioCapture: "waveform"
        case .microphone: "mic.fill"
        case .location: "location.fill"
        }
    }

    /// The System Settings pane where it is granted.
    var settingsURL: URL? {
        let anchor: String
        switch self {
        case .fullDiskAccess: anchor = "Privacy_AllFiles"
        case .accessibility: anchor = "Privacy_Accessibility"
        case .calendar: anchor = "Privacy_Calendars"
        case .reminders: anchor = "Privacy_Reminders"
        case .contacts: anchor = "Privacy_Contacts"
        case .bluetooth: anchor = "Privacy_Bluetooth"
        case .screenRecording, .audioCapture: anchor = "Privacy_ScreenCapture"
        case .microphone: anchor = "Privacy_Microphone"
        case .location: anchor = "Privacy_LocationServices"
        }
        return URL(string: "x-apple.systempreferences:com.apple.preference.security?" + anchor)
    }

    /// nil: not asked yet; otherwise granted or not.
    @MainActor
    func isGranted(notificationsReadable: Bool) -> Bool? {
        switch self {
        case .fullDiskAccess:
            return notificationsReadable
        case .accessibility:
            return AXIsProcessTrusted()
        case .calendar:
            return Self.eventKit(EKEventStore.authorizationStatus(for: .event))
        case .reminders:
            return Self.eventKit(EKEventStore.authorizationStatus(for: .reminder))
        case .contacts:
            return Self.contacts()
        case .bluetooth:
            return Self.bluetooth()
        case .screenRecording:
            return CGPreflightScreenCaptureAccess()
        case .audioCapture:
            // macOS cannot be asked; known only once real sound came through a tap.
            return UserDefaults.standard.bool(forKey: Self.audioHeardKey) ? true : nil
        case .microphone:
            return Self.microphone()
        case .location:
            return Self.location()
        }
    }

    /// The Grant button (spec C-8b): a permission never asked for is asked for with the system's
    /// prompt, since System Settings lists an app only after it asked; otherwise its pane opens.
    @MainActor
    func grant(notificationsReadable: Bool) async {
        if isGranted(notificationsReadable: notificationsReadable) == nil, await request() { return }
        // The first request adds Wingmate to the list in System Settings.
        if self == .screenRecording, !CGPreflightScreenCaptureAccess() { _ = CGRequestScreenCaptureAccess() }
        if let settingsURL { NSWorkspace.shared.open(settingsURL) }
    }

    /// Brings up the system's own question; false when there is none for this permission.
    @MainActor
    private func request() async -> Bool {
        switch self {
        case .contacts:
            _ = try? await CNContactStore().requestAccess(for: .contacts)
        case .calendar:
            _ = try? await EKEventStore().requestFullAccessToEvents()
        case .reminders:
            _ = try? await EKEventStore().requestFullAccessToReminders()
        case .audioCapture:
            Self.requestAudioCapture()
        case .microphone:
            _ = await AVCaptureDevice.requestAccess(for: .audio)
        case .location:
            Self.locationManager.requestWhenInUseAuthorization()
        default:
            return false
        }
        return true
    }

    /// A first tap brings up the system's prompt.
    @MainActor
    private static func requestAudioCapture() {
        guard #available(macOS 14.2, *), let output = SoundOutputs.current.flatMap(SoundOutputs.uid) else { return }
        _ = ProcessTap(processes: AudioProcesses.list().map(\.object), mutes: false, outputUID: output) { _, _ in }
    }

    /// A module or option in use needs it, so its absence breaks something (spec C-8d).
    @MainActor
    func isNeeded(by settings: AppSettings) -> Bool {
        switch self {
        case .fullDiskAccess: settings.isEnabled(.notifications)
        case .accessibility: true
        case .calendar: settings.isEnabled(.calendar)
        case .reminders: settings.isEnabled(.reminders)
        case .contacts: settings.callsEnabled
        case .bluetooth, .screenRecording, .microphone, .location: false
        // Only the Mixer uses it, and only once an app's level is changed (spec AV-2).
        case .audioCapture: false
        }
    }

    /// The permissions in use that are missing.
    @MainActor
    static func missing(settings: AppSettings, notificationsReadable: Bool) -> [Permission] {
        allCases.filter { $0.isNeeded(by: settings) && $0.isGranted(notificationsReadable: notificationsReadable) == false }
    }

    private static func contacts() -> Bool? {
        switch CNContactStore.authorizationStatus(for: .contacts) {
        case .notDetermined: nil
        case .authorized, .limited: true
        default: false
        }
    }

    private static func microphone() -> Bool? {
        switch AVCaptureDevice.authorizationStatus(for: .audio) {
        case .notDetermined: nil
        case .authorized: true
        default: false
        }
    }

    /// Kept, so the system's question stays up until it is answered.
    @MainActor private static let locationManager = CLLocationManager()

    @MainActor private static func location() -> Bool? {
        switch locationManager.authorizationStatus {
        case .notDetermined: nil
        case .authorizedAlways, .authorizedWhenInUse: true
        default: false
        }
    }

    private static func bluetooth() -> Bool? {
        switch CBManager.authorization {
        case .notDetermined: nil
        case .allowedAlways: true
        default: false
        }
    }

    private static func eventKit(_ status: EKAuthorizationStatus) -> Bool? {
        switch status {
        case .notDetermined: nil
        case .fullAccess: true
        default: false
        }
    }
}
