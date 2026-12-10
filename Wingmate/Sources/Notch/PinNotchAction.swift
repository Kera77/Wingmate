import SwiftUI

/// Pins the open notch, so it stays open while the user types (spec E-11c).
private struct PinNotchKey: EnvironmentKey {
    static let defaultValue: @MainActor @Sendable () -> Void = {}
}

/// Lets go of the open notch's pin, so it closes when the pointer leaves (spec R-44).
private struct UnpinNotchKey: EnvironmentKey {
    static let defaultValue: @MainActor @Sendable () -> Void = {}
}

/// Lets the open notch take the keyboard, so a reply field focused by itself can be typed
/// into without a click (spec E-27).
private struct TakeKeyboardKey: EnvironmentKey {
    static let defaultValue: @MainActor @Sendable () -> Void = {}
}

/// A reply field holds the open notch while the pointer is on it; once the pointer leaves, it
/// closes after 5 seconds, unless the pointer comes back (spec E-41).
private struct HoldForReplyKey: EnvironmentKey {
    static let defaultValue: @MainActor @Sendable () -> Void = {}
}

extension EnvironmentValues {
    var holdForReply: @MainActor @Sendable () -> Void {
        get { self[HoldForReplyKey.self] }
        set { self[HoldForReplyKey.self] = newValue }
    }

    var takeKeyboard: @MainActor @Sendable () -> Void {
        get { self[TakeKeyboardKey.self] }
        set { self[TakeKeyboardKey.self] = newValue }
    }

    var pinNotch: @MainActor @Sendable () -> Void {
        get { self[PinNotchKey.self] }
        set { self[PinNotchKey.self] = newValue }
    }

    var unpinNotch: @MainActor @Sendable () -> Void {
        get { self[UnpinNotchKey.self] }
        set { self[UnpinNotchKey.self] = newValue }
    }
}

extension View {
    /// Typing pins the open notch (spec E-11c); a reply holds it until 5 s after the pointer left (spec E-41).
    func notchHolds(_ model: NotchViewModel) -> some View {
        environment(\.pinNotch) { [model] in model.holdsForTyping = true }
            .environment(\.holdForReply) { [model] in model.holdsForReply = true }
            .environment(\.unpinNotch) { [model] in
                model.isPinned = false
                model.holdsForTyping = false
            }
    }
}
