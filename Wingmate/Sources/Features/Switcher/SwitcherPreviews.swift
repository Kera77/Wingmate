import AppKit
import ScreenCaptureKit

/// Window previews for the Thumbnails view (spec AS-7). Only when switched on: they need Screen
/// Recording, and macOS shows its sharing indicator while capturing.
enum SwitcherPreviews {
    /// Whether Screen Recording was granted; never asks.
    static var isAllowed: Bool { CGPreflightScreenCaptureAccess() }

    /// Asks for Screen Recording (the system's prompt, once).
    static func requestAccess() {
        _ = CGRequestScreenCaptureAccess()
    }

    /// Asks the capture service for its window list only, so it is awake when the previews are
    /// wanted a moment later (spec AS-24).
    static func wake() {
        guard isAllowed else { return }
        Task.detached(priority: .userInitiated) {
            _ = try? await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: true)
        }
    }

    /// Small images of the windows, by window id; empty without permission. All windows at once,
    /// not one after the other, so the previews come in together (spec AS-24).
    static func capture(_ items: [SwitcherItem]) async -> [CGWindowID: NSImage] {
        guard isAllowed, let content = try? await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: false)
        else { return [:] }
        let wanted = Set(items.map(\.windowID))
        let windows = content.windows.filter { wanted.contains($0.windowID) }
        let images = await withTaskGroup(of: (CGWindowID, CGImage?).self) { group in
            for window in windows {
                nonisolated(unsafe) let window = window
                group.addTask { (window.windowID, await image(of: window)) }
            }
            var result: [CGWindowID: CGImage] = [:]
            for await (id, image) in group { if let image { result[id] = image } }
            return result
        }
        return images.mapValues { NSImage(cgImage: $0, size: NSSize(width: $0.width, height: $0.height)) }
    }

    private static func image(of window: SCWindow) async -> CGImage? {
        let configuration = SCStreamConfiguration()
        let scale = min(1, 480 / max(window.frame.width, 1))
        configuration.width = max(Int(window.frame.width * scale), 1)
        configuration.height = max(Int(window.frame.height * scale), 1)
        configuration.showsCursor = false
        let filter = SCContentFilter(desktopIndependentWindow: window)
        return try? await SCScreenshotManager.captureImage(contentFilter: filter, configuration: configuration)
    }
}
