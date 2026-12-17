import AppKit

/// How the spaces look (spec MB-1, MB-13, MB-36).
extension MenuBarSpacerService {
    static func image(for style: MenuBarSpacer.Style, isOpen: Bool) -> NSImage? {
        switch style {
        case .arrow: NSImage(systemSymbolName: isOpen ? "chevron.right" : "chevron.left", accessibilityDescription: nil)
        case .empty: nil
        case .line: lineImage
        case .dot: dotImage
        case .dots: dotsImage
        case .doubleLine: doubleLineImage
        }
    }

    /// A drawing tinted like the other menu bar icons.
    private static func template(width: CGFloat, _ draw: @escaping @Sendable (NSRect) -> Void) -> NSImage {
        let image = NSImage(size: NSSize(width: width, height: 16), flipped: false) { rect in
            NSColor.black.setFill()
            draw(rect)
            return true
        }
        image.isTemplate = true
        return image
    }

    /// A thin vertical line.
    private static let lineImage = template(width: 2) { rect in
        NSBezierPath(roundedRect: NSRect(x: 0.5, y: 1, width: 1, height: rect.height - 2), xRadius: 0.5, yRadius: 0.5).fill()
    }

    /// A small dot in the middle (spec MB-13).
    private static let dotImage = template(width: 4) { rect in
        NSBezierPath(ovalIn: NSRect(x: 0.5, y: rect.midY - 1.5, width: 3, height: 3)).fill()
    }

    /// Three dots, one under the other (spec MB-13).
    private static let dotsImage = template(width: 4) { rect in
        for offset in [-5.0, 0, 5] {
            NSBezierPath(ovalIn: NSRect(x: 1, y: rect.midY + offset - 1, width: 2, height: 2)).fill()
        }
    }

    /// Two thin lines side by side (spec MB-13).
    private static let doubleLineImage = template(width: 5) { rect in
        for left in [0.5, 3.5] {
            NSBezierPath(roundedRect: NSRect(x: left, y: 2, width: 1, height: rect.height - 4), xRadius: 0.5, yRadius: 0.5).fill()
        }
    }
}
