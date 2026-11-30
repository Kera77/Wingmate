import CoreGraphics
import Foundation
import Vision

/// Finds sensitive text on a shot for Redact (spec SH-20): e-mail addresses, phone numbers, card
/// numbers, IBANs, IP addresses and token-like strings. The text is read on the Mac, offline.
enum SensitiveText {
    private static let patterns: [String] = [
        // E-mail
        #"[A-Za-z0-9._%+\-]+@[A-Za-z0-9.\-]+\.[A-Za-z]{2,}"#,
        // IBAN
        #"\b[A-Z]{2}\d{2}(?:[ ]?[A-Z0-9]{4}){2,7}(?:[ ]?[A-Z0-9]{1,4})?\b"#,
        // Card number: 13–19 digits in groups
        #"\b(?:\d[ \-]?){12,18}\d\b"#,
        // IPv4
        #"\b(?:\d{1,3}\.){3}\d{1,3}\b"#,
        // Phone: +36 30 123 4567, (06) 1-234-5678
        #"(?:\+|\b0)\d[\d \-()/]{6,}\d"#,
        // Token-like: 20+ letters and digits mixed
        #"\b(?=[A-Za-z0-9_\-]*\d)(?=[A-Za-z0-9_\-]*[A-Za-z])[A-Za-z0-9_\-]{20,}\b"#
    ]

    /// The sensitive parts of a text.
    static func ranges(in text: String) -> [Range<String.Index>] {
        var found: [Range<String.Index>] = []
        for pattern in patterns {
            guard let regex = try? NSRegularExpression(pattern: pattern) else { continue }
            for match in regex.matches(in: text, range: NSRange(text.startIndex..., in: text)) {
                guard let range = Range(match.range, in: text), !found.contains(where: { $0.overlaps(range) }) else { continue }
                found.append(range)
            }
        }
        return found
    }

    /// Where on the image (pixels, top left origin) sensitive text is.
    nonisolated static func boxes(in image: CGImage) async -> [CGRect] {
        await Task.detached(priority: .userInitiated) {
            let request = VNRecognizeTextRequest()
            request.recognitionLevel = .accurate
            request.usesLanguageCorrection = false
            let handler = VNImageRequestHandler(cgImage: image)
            guard (try? handler.perform([request])) != nil else { return [] }
            let width = CGFloat(image.width)
            let height = CGFloat(image.height)
            var boxes: [CGRect] = []
            for observation in request.results ?? [] {
                guard let candidate = observation.topCandidates(1).first else { continue }
                for range in ranges(in: candidate.string) {
                    guard let box = try? candidate.boundingBox(for: range)?.boundingBox else { continue }
                    // Vision's box is normalized with its origin at the bottom left; a little margin.
                    let rect = CGRect(
                        x: box.minX * width, y: (1 - box.maxY) * height, width: box.width * width, height: box.height * height
                    )
                    boxes.append(rect.insetBy(dx: -rect.height * 0.25, dy: -rect.height * 0.2).integral)
                }
            }
            return boxes
        }.value
    }
}
