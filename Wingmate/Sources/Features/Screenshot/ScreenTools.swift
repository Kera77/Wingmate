import AppKit
import Vision

/// Text, QR codes and colours from the screen, read on the Mac (spec SH-43…SH-46).
enum ScreenTools {
    /// The lines of text on the image, top to bottom.
    nonisolated static func text(in image: CGImage) async -> String {
        await Task.detached(priority: .userInitiated) {
            let request = VNRecognizeTextRequest()
            request.recognitionLevel = .accurate
            request.automaticallyDetectsLanguage = true
            request.recognitionLanguages = ["en-US", "hu-HU"]
            try? VNImageRequestHandler(cgImage: image).perform([request])
            return (request.results ?? []).compactMap { $0.topCandidates(1).first?.string }.joined(separator: "\n")
        }.value
    }

    /// What the QR codes and barcodes on the image hold.
    nonisolated static func codes(in image: CGImage) async -> [String] {
        await Task.detached(priority: .userInitiated) {
            let request = VNDetectBarcodesRequest()
            try? VNImageRequestHandler(cgImage: image).perform([request])
            return (request.results ?? []).compactMap(\.payloadStringValue)
        }.value
    }

    static func wordCount(_ text: String) -> Int {
        text.split(whereSeparator: { $0.isWhitespace }).count
    }

    /// A web link a code holds, opened only on a click (spec SH-45).
    static func webLink(_ text: String) -> URL? {
        guard let url = URL(string: text.trimmingCharacters(in: .whitespacesAndNewlines)),
              let scheme = url.scheme?.lowercased(), scheme == "http" || scheme == "https" else { return nil }
        return url
    }
}

/// How a picked colour is copied (spec SH-46).
enum ColorFormat: String, CaseIterable, Identifiable, Sendable {
    case hex, rgb, hsl, swiftUI

    var id: String { rawValue }

    var title: String {
        switch self {
        case .hex: "HEX"
        case .rgb: "RGB"
        case .hsl: "HSL"
        case .swiftUI: "SwiftUI"
        }
    }

    /// The colour in sRGB, as text.
    func text(red: Double, green: Double, blue: Double) -> String {
        let channels = [red, green, blue].map { Int(($0 * 255).rounded()) }
        switch self {
        case .hex:
            return "#" + channels.map { String(format: "%02X", min(max($0, 0), 255)) }.joined()
        case .rgb:
            return "rgb(\(channels[0]), \(channels[1]), \(channels[2]))"
        case .hsl:
            let hsl = HSL(red: red, green: green, blue: blue)
            return "hsl(\(hsl.hue), \(hsl.saturation)%, \(hsl.lightness)%)"
        case .swiftUI:
            let parts = [red, green, blue].map { String(format: "%.3f", $0) }
            return "Color(red: \(parts[0]), green: \(parts[1]), blue: \(parts[2]))"
        }
    }
}

/// A colour's hue (degrees), saturation and lightness (percent).
struct HSL: Equatable {
    let hue: Int
    let saturation: Int
    let lightness: Int

    init(red: Double, green: Double, blue: Double) {
        let high = max(red, green, blue), low = min(red, green, blue)
        let light = (high + low) / 2
        lightness = Int((light * 100).rounded())
        guard high != low else {
            hue = 0
            saturation = 0
            return
        }
        let delta = high - low
        let sat = light > 0.5 ? delta / (2 - high - low) : delta / (high + low)
        var degrees: Double
        switch high {
        case red: degrees = (green - blue) / delta + (green < blue ? 6 : 0)
        case green: degrees = (blue - red) / delta + 2
        default: degrees = (red - green) / delta + 4
        }
        hue = Int((degrees * 60).rounded()) % 360
        saturation = Int((sat * 100).rounded())
    }
}
