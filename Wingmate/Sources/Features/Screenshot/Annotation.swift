import AppKit
import CoreImage

/// The editor's colours (spec SH-8).
enum EditorColor: String, CaseIterable, Identifiable, Sendable {
    case red, orange, yellow, green, blue, purple, white, black

    var id: String { rawValue }

    var nsColor: NSColor {
        switch self {
        case .red: NSColor(srgbRed: 1, green: 0.23, blue: 0.19, alpha: 1)
        case .orange: NSColor(srgbRed: 1, green: 0.58, blue: 0, alpha: 1)
        case .yellow: NSColor(srgbRed: 1, green: 0.84, blue: 0.04, alpha: 1)
        case .green: NSColor(srgbRed: 0.2, green: 0.78, blue: 0.35, alpha: 1)
        case .blue: NSColor(srgbRed: 0.04, green: 0.52, blue: 1, alpha: 1)
        case .purple: NSColor(srgbRed: 0.69, green: 0.32, blue: 0.87, alpha: 1)
        case .white: .white
        case .black: .black
        }
    }

    /// "#RRGGBBAA" for a colour, to keep the recent ones (spec SH-17).
    static func hex(_ color: NSColor) -> String {
        let rgb = color.usingColorSpace(.sRGB) ?? color
        let parts = [rgb.redComponent, rgb.greenComponent, rgb.blueComponent, rgb.alphaComponent]
        return "#" + parts.map { String(format: "%02X", Int(($0 * 255).rounded())) }.joined()
    }

    static func color(hex: String) -> NSColor? {
        let digits = hex.trimmingCharacters(in: CharacterSet(charactersIn: "#"))
        guard digits.count == 8 || digits.count == 6, let value = UInt64(digits, radix: 16) else { return nil }
        let full = digits.count == 6 ? value << 8 | 0xFF : value
        func part(_ shift: UInt64) -> CGFloat { CGFloat((full >> shift) & 0xFF) / 255 }
        return NSColor(srgbRed: part(24), green: part(16), blue: part(8), alpha: part(0))
    }

    /// One of the eight, so it is no custom colour.
    static func isPreset(_ color: NSColor) -> Bool {
        allCases.contains { hex($0.nsColor) == hex(color) }
    }
}

/// The last five custom colours, kept across restarts (spec SH-17).
enum RecentEditorColors {
    static let key = "screenshotRecentColors"
    static let limit = 5

    static func all(_ defaults: UserDefaults = .standard) -> [NSColor] {
        (defaults.stringArray(forKey: key) ?? []).compactMap(EditorColor.color(hex:))
    }

    static func remember(_ color: NSColor, _ defaults: UserDefaults = .standard) {
        guard !EditorColor.isPreset(color) else { return }
        let hex = EditorColor.hex(color)
        let kept = (defaults.stringArray(forKey: key) ?? []).filter { $0 != hex }
        defaults.set(Array(([hex] + kept).prefix(limit)), forKey: key)
    }
}

/// One thing drawn on the shot, in the image's pixels from its top left (spec SH-8).
struct Annotation: Identifiable, Equatable {
    enum Shape: Equatable {
        case arrow(CGPoint, CGPoint)
        case line(CGPoint, CGPoint)
        case rectangle(CGRect)
        case ellipse(CGRect)
        case pencil([CGPoint])
        case highlighter([CGPoint])
        case pixelate(CGRect)
        /// Hides what is under it for good (spec SH-18, SH-19); `width` is the blur's radius.
        case blur(CGRect)
        /// A round loupe showing what is under it twice as large (spec SH-21).
        case magnifier(CGRect)
        case counter(CGPoint, Int)
        case text(CGPoint, String)
    }

    let id = UUID()
    var shape: Shape
    var color: NSColor
    /// Line width in image pixels.
    var width: CGFloat

    nonisolated static func rect(_ start: CGPoint, _ end: CGPoint) -> CGRect {
        CGRect(x: min(start.x, end.x), y: min(start.y, end.y), width: abs(start.x - end.x), height: abs(start.y - end.y))
    }

    /// The two sides of an arrow's head at `tip`, coming from `tail`.
    nonisolated static func arrowHead(from tail: CGPoint, to tip: CGPoint, length: CGFloat) -> (CGPoint, CGPoint) {
        let angle = atan2(tip.y - tail.y, tip.x - tail.x)
        let spread = CGFloat.pi / 7
        return (
            CGPoint(x: tip.x - length * cos(angle - spread), y: tip.y - length * sin(angle - spread)),
            CGPoint(x: tip.x - length * cos(angle + spread), y: tip.y - length * sin(angle + spread))
        )
    }
}

/// Draws the shot and its annotations into a context whose origin is at the top left (y down):
/// the editor's canvas and the saved file use the same code (spec SH-8, SH-9).
enum AnnotationRenderer {
    /// The image with everything drawn on it, cut to `crop`.
    static func render(_ image: CGImage, annotations: [Annotation], crop: CGRect?, effects: AnnotationEffects) -> CGImage? {
        let area = (crop ?? CGRect(x: 0, y: 0, width: image.width, height: image.height)).integral
        guard area.width >= 1, area.height >= 1, let context = CGContext(
            data: nil, width: Int(area.width), height: Int(area.height), bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return nil }
        context.translateBy(x: 0, y: area.height)
        context.scaleBy(x: 1, y: -1)
        context.translateBy(x: -area.minX, y: -area.minY)
        draw(image, annotations: annotations, effects: effects, in: context)
        return context.makeImage()
    }

    static func draw(_ image: CGImage, annotations: [Annotation], effects: AnnotationEffects, in context: CGContext) {
        let full = CGRect(x: 0, y: 0, width: image.width, height: image.height)
        drawImage(image, in: full, context: context)
        for annotation in annotations { draw(annotation, effects: effects, full: full, in: context) }
    }

    /// CGImages are drawn bottom up: flip them for the top-left context.
    static func drawImage(_ image: CGImage, in rect: CGRect, context: CGContext) {
        context.saveGState()
        context.translateBy(x: rect.minX, y: rect.maxY)
        context.scaleBy(x: 1, y: -1)
        context.draw(image, in: CGRect(origin: .zero, size: rect.size))
        context.restoreGState()
    }

    static func draw(_ annotation: Annotation, effects: AnnotationEffects, full: CGRect, in context: CGContext) {
        let color = annotation.color.cgColor
        context.saveGState()
        defer { context.restoreGState() }
        context.setStrokeColor(color)
        context.setFillColor(color)
        context.setLineWidth(annotation.width)
        context.setLineCap(.round)
        context.setLineJoin(.round)
        switch annotation.shape {
        case let .arrow(start, end):
            context.strokeLineSegments(between: [start, end])
            let head = Annotation.arrowHead(from: start, to: end, length: annotation.width * 4.5)
            context.addLines(between: [head.0, end, head.1])
            context.closePath()
            context.fillPath()
        case let .line(start, end):
            context.strokeLineSegments(between: [start, end])
        case let .rectangle(rect):
            context.stroke(rect)
        case let .ellipse(rect):
            context.strokeEllipse(in: rect)
        case let .pencil(points):
            stroke(points, in: context)
        case let .highlighter(points):
            context.setStrokeColor(annotation.color.withAlphaComponent(0.35).cgColor)
            context.setLineWidth(annotation.width * 5)
            context.setLineCap(.butt)
            context.setBlendMode(.multiply)
            stroke(points, in: context)
        case .pixelate, .blur, .magnifier:
            drawEffect(annotation, effects: effects, full: full, in: context)
        case let .counter(center, number):
            drawCounter(number, at: center, radius: annotation.width * 3.2, color: annotation.color, in: context)
        case let .text(origin, string):
            drawText(string, at: origin, size: annotation.width * 6, color: annotation.color, in: context)
        }
    }

    private static func stroke(_ points: [CGPoint], in context: CGContext) {
        guard let first = points.first else { return }
        context.move(to: first)
        points.dropFirst().forEach { context.addLine(to: $0) }
        context.strokePath()
    }

    /// Pixelate, Blur and Magnifier: parts of the shot's filtered copies.
    private static func drawEffect(_ annotation: Annotation, effects: AnnotationEffects, full: CGRect, in context: CGContext) {
        switch annotation.shape {
        case let .pixelate(rect):
            guard let pixelated = effects.pixelated else { return }
            context.clip(to: rect)
            drawImage(pixelated, in: full, context: context)
        case let .blur(rect):
            guard let blurred = effects.blurred(radius: annotation.width) else { return }
            context.clip(to: rect)
            drawImage(blurred, in: full, context: context)
        case let .magnifier(rect):
            drawMagnifier(rect, image: effects.image, full: full, in: context)
        default:
            break
        }
    }

    /// A circle of the original shot, twice as large around its centre, with a white rim and a
    /// shadow (spec SH-21).
    private static func drawMagnifier(_ rect: CGRect, image: CGImage, full: CGRect, in context: CGContext) {
        guard rect.width > 2 else { return }
        let rim = max(rect.width / 60, 2)
        context.setShadow(offset: CGSize(width: 0, height: rim), blur: rim * 4, color: NSColor.black.withAlphaComponent(0.5).cgColor)
        context.setFillColor(NSColor.white.cgColor)
        context.fillEllipse(in: rect)
        context.setShadow(offset: .zero, blur: 0)
        context.saveGState()
        context.addEllipse(in: rect)
        context.clip()
        context.translateBy(x: rect.midX, y: rect.midY)
        context.scaleBy(x: 2, y: 2)
        context.translateBy(x: -rect.midX, y: -rect.midY)
        context.interpolationQuality = .high
        drawImage(image, in: full, context: context)
        context.restoreGState()
        context.setStrokeColor(NSColor.white.cgColor)
        context.setLineWidth(rim)
        context.strokeEllipse(in: rect.insetBy(dx: rim / 2, dy: rim / 2))
    }

    /// Black numbers on light colours, white on dark ones.
    static func isLight(_ color: NSColor) -> Bool {
        let rgb = color.usingColorSpace(.sRGB) ?? color
        return 0.299 * rgb.redComponent + 0.587 * rgb.greenComponent + 0.114 * rgb.blueComponent > 0.65
    }

    private static func drawCounter(_ number: Int, at center: CGPoint, radius: CGFloat, color: NSColor, in context: CGContext) {
        context.fillEllipse(in: CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2))
        let text = "\(number)" as NSString
        let textColor: NSColor = isLight(color) ? .black : .white
        let attributes: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: radius * 1.15, weight: .bold), .foregroundColor: textColor
        ]
        let size = text.size(withAttributes: attributes)
        let origin = CGPoint(x: center.x - size.width / 2, y: center.y - size.height / 2)
        withAppKit(context) { text.draw(at: origin, withAttributes: attributes) }
    }

    private static func drawText(_ string: String, at origin: CGPoint, size: CGFloat, color: NSColor, in context: CGContext) {
        let attributes: [NSAttributedString.Key: Any] = [.font: NSFont.systemFont(ofSize: size, weight: .semibold), .foregroundColor: color]
        withAppKit(context) { (string as NSString).draw(at: origin, withAttributes: attributes) }
    }

    /// AppKit text drawing into the top-left context.
    private static func withAppKit(_ context: CGContext, _ body: () -> Void) {
        let previous = NSGraphicsContext.current
        NSGraphicsContext.current = NSGraphicsContext(cgContext: context, flipped: true)
        body()
        NSGraphicsContext.current = previous
    }

    /// The whole shot in large blocks, cut out where something is pixelated.
    static func pixelated(_ image: CGImage) -> CGImage? {
        let input = CIImage(cgImage: image)
        guard let filter = CIFilter(name: "CIPixellate") else { return nil }
        filter.setValue(input.clampedToExtent(), forKey: kCIInputImageKey)
        filter.setValue(max(Double(max(image.width, image.height)) / 90, 8), forKey: kCIInputScaleKey)
        guard let output = filter.outputImage?.cropped(to: input.extent) else { return nil }
        return CIContext().createCGImage(output, from: input.extent)
    }
}

/// The shot's filtered copies the effects cut from, made once and kept (spec SH-8, SH-18).
/// Drawn from the editor's canvas and when saving; a lock guards the cache.
nonisolated final class AnnotationEffects: @unchecked Sendable {
    let image: CGImage
    private let lock = NSLock()
    private var pixelatedCache: CGImage??
    private var blurredCache: [Int: CGImage] = [:]

    init(image: CGImage) {
        self.image = image
    }

    var pixelated: CGImage? {
        lock.withLock {
            if let cached = pixelatedCache { return cached }
            let made = AnnotationRenderer.pixelated(image)
            pixelatedCache = .some(made)
            return made
        }
    }

    func blurred(radius: CGFloat) -> CGImage? {
        let key = max(Int(radius.rounded()), 1)
        return lock.withLock {
            if let cached = blurredCache[key] { return cached }
            let made = Self.blurred(image, radius: CGFloat(key))
            blurredCache[key] = made
            return made
        }
    }

    /// Coarse blocks first, then noise, then the blur: nothing of the text is left to sharpen back
    /// (spec SH-19).
    nonisolated static func blurred(_ image: CGImage, radius: CGFloat) -> CGImage? {
        let input = CIImage(cgImage: image)
        guard let pixellate = CIFilter(name: "CIPixellate"), let blur = CIFilter(name: "CIGaussianBlur"),
              let noise = CIFilter(name: "CIRandomGenerator")?.outputImage
        else { return nil }
        pixellate.setValue(input.clampedToExtent(), forKey: kCIInputImageKey)
        pixellate.setValue(max(radius, 4), forKey: kCIInputScaleKey)
        guard let blocks = pixellate.outputImage else { return nil }
        // Grey noise of ±6%, added onto the blocks.
        let grain = noise.applyingFilter("CIColorMatrix", parameters: [
            "inputRVector": CIVector(x: 0.12, y: 0, z: 0, w: 0), "inputGVector": CIVector(x: 0.12, y: 0, z: 0, w: 0),
            "inputBVector": CIVector(x: 0.12, y: 0, z: 0, w: 0), "inputAVector": CIVector(x: 0, y: 0, z: 0, w: 0),
            "inputBiasVector": CIVector(x: -0.06, y: -0.06, z: -0.06, w: 1)
        ])
        let noisy = grain.applyingFilter("CIAdditionCompositing", parameters: [kCIInputBackgroundImageKey: blocks])
        blur.setValue(noisy, forKey: kCIInputImageKey)
        blur.setValue(radius, forKey: kCIInputRadiusKey)
        guard let output = blur.outputImage?.cropped(to: input.extent) else { return nil }
        return CIContext().createCGImage(output, from: input.extent)
    }
}
