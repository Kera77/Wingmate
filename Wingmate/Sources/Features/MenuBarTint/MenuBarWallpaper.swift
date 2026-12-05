import AppKit
import ImageIO
import UniformTypeIdentifiers

/// While the tint lies under the menu bar's titles, each display's wallpaper is swapped for a copy
/// whose menu bar strip is black: macOS picks the titles' colour from the wallpaper there, so they
/// stay fully white over any tint. Turned off, the original comes back (spec MB-20).
@MainActor
enum MenuBarWallpaper {
    private static let originalsKey = "menuBarWallpaperOriginals"

    static var folder: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Wingmate/MenuBarWallpaper", isDirectory: true)
    }

    /// Our copy's path → the wallpaper it was made from; kept per copy, since every Space has its own.
    private static var originals: [String: String] {
        get { UserDefaults.standard.dictionary(forKey: originalsKey) as? [String: String] ?? [:] }
        set { UserDefaults.standard.set(newValue, forKey: originalsKey) }
    }

    /// `bars`: the menu bar's height on each display that has one. Acts on the current Space.
    static func apply(_ isOn: Bool, bars: [(NSScreen, CGFloat)]) {
        let screens = isOn ? bars : NSScreen.screens.map { ($0, CGFloat(0)) }
        for (screen, height) in screens {
            guard let current = NSWorkspace.shared.desktopImageURL(for: screen) else { continue }
            let ours = current.path.hasPrefix(folder.path)
            let original = ours ? originals[current.path].map { URL(fileURLWithPath: $0) } : current
            guard let original else { continue }
            if !isOn {
                if ours { set(original, on: screen) }
                continue
            }
            let scale = screen.backingScaleFactor
            let size = CGSize(width: screen.frame.width * scale, height: screen.frame.height * scale)
            let copy = folder.appendingPathComponent(copyName(original, size: size, bar: height * screen.backingScaleFactor))
            guard copy != current else { continue }
            if !FileManager.default.fileExists(atPath: copy.path) {
                guard let image = blackened(original, size: size, bar: height * screen.backingScaleFactor), write(image, to: copy)
                else { continue }
            }
            originals[copy.path] = original.path
            set(copy, on: screen)
        }
    }

    private static func set(_ url: URL, on screen: NSScreen) {
        let options: [NSWorkspace.DesktopImageOptionKey: Any] = [
            .imageScaling: NSImageScaling.scaleProportionallyUpOrDown.rawValue, .allowClipping: true
        ]
        do { try NSWorkspace.shared.setDesktopImageURL(url, for: screen, options: options) } catch {
            DiagnosticsLog.append("menubar", "wallpaper not set: \(error.localizedDescription)")
        }
    }

    /// The same original, display size and bar give the same file, so Spaces can share it.
    nonisolated static func copyName(_ original: URL, size: CGSize, bar: CGFloat) -> String {
        var hash: UInt64 = 5381
        for byte in original.path.utf8 { hash = hash &* 33 &+ UInt64(byte) }
        return "\(String(hash, radix: 36))-\(Int(size.width))x\(Int(size.height))-\(Int(bar.rounded())).png"
    }

    // shortcut: the copy is drawn filling the display (the default); an original set to Fit or
    // Center looks cropped while the tint is on. Upgrade if anyone uses those.
    /// The wallpaper as the display shows it, its top `bar` pixels black.
    nonisolated static func blackened(_ url: URL, size: CGSize, bar: CGFloat) -> CGImage? {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let image = CGImageSourceCreateImageAtIndex(source, 0, nil),
              let context = CGContext(
                  data: nil, width: Int(size.width), height: Int(size.height), bitsPerComponent: 8, bytesPerRow: 0,
                  space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
              )
        else { return nil }
        let scale = max(size.width / CGFloat(image.width), size.height / CGFloat(image.height))
        let drawn = CGSize(width: CGFloat(image.width) * scale, height: CGFloat(image.height) * scale)
        context.interpolationQuality = .high
        let origin = CGPoint(x: (size.width - drawn.width) / 2, y: (size.height - drawn.height) / 2)
        context.draw(image, in: CGRect(origin: origin, size: drawn))
        context.setFillColor(CGColor(gray: 0, alpha: 1))
        context.fill(CGRect(x: 0, y: size.height - bar, width: size.width, height: bar))
        return context.makeImage()
    }

    private static func write(_ image: CGImage, to url: URL) -> Bool {
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        guard let target = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil) else { return false }
        CGImageDestinationAddImage(target, image, nil)
        return CGImageDestinationFinalize(target)
    }
}
