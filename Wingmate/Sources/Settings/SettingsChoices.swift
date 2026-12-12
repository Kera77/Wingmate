import Foundation
import Observation

/// Where the settings open (spec C-2).
enum SettingsPresentation: String, CaseIterable, Sendable {
    /// Inside the opened notch panel.
    case notch
    /// In a separate window.
    case window
}

/// The look of the open notch and the menu bar panels (spec D-1).
enum NotchDesign: String, CaseIterable, Sendable {
    /// Black, like the notch itself.
    case black
    /// Liquid glass (macOS 26 and later; black before).
    case glass
    /// Black at the top, turning into glass downwards.
    case blend
    /// Black top row, glass below it, split by a sharp line (spec D-24).
    case split

    var title: String {
        switch self {
        case .black: "Black"
        case .glass: "Liquid glass"
        case .blend: "Black to glass"
        case .split: "Black over glass"
        }
    }
}

/// Notifications under the closed notch stay plain black, whatever the design (spec D-28).
@MainActor
@Observable
final class NotificationLook {
    static let shared = NotificationLook()
    nonisolated static let blackKey = "blackNotifications"

    var black: Bool {
        didSet { UserDefaults.standard.set(black, forKey: Self.blackKey) }
    }

    init() {
        black = UserDefaults.standard.bool(forKey: Self.blackKey)
    }

    /// Not the AI apps': their "finished" looks like Wingmate's own notices (spec D-60).
    func isBlack(app: String?) -> Bool { black && !Self.isAI(app) }

    static func isAI(_ app: String?) -> Bool {
        AIProvider.allCases.contains { provider in app.map(provider.bundleIdentifiers.contains) ?? false }
    }
}

/// The design on displays without a notch (spec D-56) and the glass pill (spec D-57).
@MainActor
@Observable
final class DisplayLook {
    static let shared = DisplayLook()
    nonisolated static let externalDesignKey = "externalDesign"
    nonisolated static let glassPillKey = "glassPill"

    /// nil: the same design as the Mac's own display.
    var externalDesign: NotchDesign? {
        didSet { UserDefaults.standard.set(externalDesign?.rawValue ?? "", forKey: Self.externalDesignKey) }
    }

    var glassPill: Bool {
        didSet { UserDefaults.standard.set(glassPill, forKey: Self.glassPillKey) }
    }

    init() {
        externalDesign = UserDefaults.standard.string(forKey: Self.externalDesignKey).flatMap(NotchDesign.init(rawValue:))
        glassPill = UserDefaults.standard.bool(forKey: Self.glassPillKey)
    }

    /// The design a display's notch shows.
    func design(_ main: NotchDesign, hasNotch: Bool) -> NotchDesign {
        hasNotch ? main : externalDesign ?? main
    }
}

/// How the notch looks on a display without a physical notch (spec D-7).
enum ExternalNotchStyle: String, CaseIterable, Sendable {
    /// Joined to the top edge, like a notch.
    case notch
    /// A capsule floating a little below the top edge.
    case pill

    var title: String {
        switch self {
        case .notch: "Notch"
        case .pill: "Pill"
        }
    }
}

/// Where the small notices of the closed notch stand (spec PV-66).
enum NoticePlacement: String, CaseIterable, Sendable {
    /// Dropping down under the notch.
    case dropDown
    /// In the notch's line, on both sides of it.
    case beside
}
