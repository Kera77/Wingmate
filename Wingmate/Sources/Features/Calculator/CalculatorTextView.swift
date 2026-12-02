import AppKit

/// One calculated line: the formatted result and where its line is in the text view.
struct CalculatorResultRow {
    let text: String
    /// Line rect in the text view's coordinates.
    let lineRect: NSRect
    /// The line's baseline, in the text view's coordinates: results sit on it, so a line that
    /// gains its line spacing (a new line after it) does not move them (spec SZ-16).
    var baseline: CGFloat = 0
    /// A block's Σ or chain result on the empty line after it (spec SZ-20, SZ-22): green.
    var block: CalculatorSheet.Block?
    /// The line's index, which names a Σ for the Option-click average (spec SZ-28).
    var line = 0
    /// A currency result's rate, for its tooltip; stale: shown orange (spec SZ-40, SZ-41).
    var note: String?
    var isStale = false
}

/// Plain text editor of the calculator notepad. The results live in `resultsView`, a column
/// on its right edge that scrolls with the text (spec SZ-2).
final class CalculatorTextView: EditingTextView {
    static let resultColumnWidth: CGFloat = 130

    static var editorFont: NSFont {
        NSFont.monospacedDigitSystemFont(ofSize: 14, weight: .regular)
    }

    let resultsView = CalculatorResultsView()

    /// Scroll view with a fully configured editor as its document view.
    static func makeScrollView(text: String) -> NSScrollView {
        // TextKit 1: the result rows come from the layout manager's line rects.
        let textView = CalculatorTextView(usingTextLayoutManager: false)
        textView.configurePlainText(font: editorFont, caretColor: CalculatorResultsView.resultColor, lineSpacing: 5)
        textView.textContainerInset = NSSize(width: 4, height: 6)
        textView.textContainer?.widthTracksTextView = false
        textView.placeholder = "Type a calculation, e.g. 1200 * 1.27"
        textView.string = text

        textView.resultsView.textView = textView
        textView.addSubview(textView.resultsView)
        return textView.embedInScrollView()
    }

    override var string: String {
        didSet { refreshResults() }
    }

    override func didChangeText() {
        super.didChangeText()
        refreshResults()
        logShiftedAncestors()
    }

    private var lastShift = ""

    /// Logs a view above the editor that moved out of place (spec SZ-18): the notch content
    /// sliding up shows here, with the view that moved.
    func logShiftedAncestors() {
        var shifted: [String] = []
        var view = enclosingScrollView?.superview
        while let current = view {
            if current.bounds.origin != .zero { shifted.append("\(type(of: current)) \(current.bounds.origin)") }
            view = current.superview
        }
        let line = shifted.joined(separator: ", ")
        guard line != lastShift else { return }
        lastShift = line
        DiagnosticsLog.append("calculator", line.isEmpty ? "content in place" : "content moved: \(line)")
    }

    override func setFrameSize(_ newSize: NSSize) {
        super.setFrameSize(newSize)
        // Keep the text out of the result column.
        let width = max(newSize.width - Self.resultColumnWidth, 60)
        if let textContainer, textContainer.containerSize.width != width {
            textContainer.containerSize = NSSize(width: width, height: .greatestFiniteMagnitude)
        }
        resultsView.frame = NSRect(
            x: max(newSize.width - Self.resultColumnWidth, 0), y: 0,
            width: Self.resultColumnWidth, height: newSize.height
        )
        refreshResults()
    }

    /// The lines that are calculations, with their results, and the blocks' sums.
    func resultRows() -> [CalculatorResultRow] {
        guard let layoutManager, textContainer != nil else { return [] }
        let text = string as NSString
        let origin = textContainerOrigin
        var ranges: [NSRange] = []
        var location = 0
        while location < text.length {
            let range = text.paragraphRange(for: NSRange(location: location, length: 0))
            location = NSMaxRange(range)
            ranges.append(range)
        }
        // The empty last line after a final newline holds the last block's Σ (spec SZ-20).
        let hasExtraLine = text.length == 0 || text.hasSuffix("\n")
        var lines = ranges.map { text.substring(with: $0).trimmingCharacters(in: .newlines) }
        if hasExtraLine { lines.append("") }
        // The lines together: variables and totals depend on the lines above (spec SZ-12).
        let sheet = CalculatorSheet.analyze(lines, autoSum: CalculatorSheet.autoSumsBlocks)
        var rows: [CalculatorResultRow] = []
        // The baseline's distance from the line's top, taken from a line with text: an empty
        // line's newline glyph sits lower, which pushed its Σ onto the next line (spec SZ-35).
        var baselineOffset = Self.editorFont.ascender
        if let real = ranges.indices.last(where: { !lines[$0].isEmpty }) {
            let glyphIndex = layoutManager.glyphIndexForCharacter(at: ranges[real].location)
            baselineOffset = layoutManager.location(forGlyphAt: glyphIndex).y
        }
        for (index, line) in sheet.lines.enumerated() {
            let block = sheet.block(onFooter: index)
            guard let shown = block?.shown ?? line.result else { continue }
            var lineRect: NSRect
            var baseline: CGFloat
            if index < ranges.count {
                let glyphIndex = layoutManager.glyphIndexForCharacter(at: ranges[index].location)
                lineRect = layoutManager.lineFragmentRect(forGlyphAt: glyphIndex, effectiveRange: nil)
                baseline = lineRect.minY + (lines[index].isEmpty ? baselineOffset : layoutManager.location(forGlyphAt: glyphIndex).y)
            } else {
                lineRect = layoutManager.extraLineFragmentRect
                guard !lineRect.isEmpty else { continue }
                baseline = lineRect.minY + baselineOffset
            }
            baseline += origin.y
            rows.append(CalculatorResultRow(
                text: shown, lineRect: lineRect.offsetBy(dx: origin.x, dy: origin.y), baseline: baseline, block: block, line: index,
                note: block == nil ? line.note : nil, isStale: block == nil && line.isStale
            ))
        }
        return rows
    }

    /// Ready to type: the keyboard goes here and the caret waits on a new line at the end
    /// (spec SZ-10).
    func focusForTyping() {
        guard let window else { return }
        window.makeFirstResponder(self)
        if !string.isEmpty, !string.hasSuffix("\n"), let storage = textStorage {
            let end = NSRange(location: storage.length, length: 0)
            if shouldChangeText(in: end, replacementString: "\n") {
                storage.replaceCharacters(in: end, with: NSAttributedString(string: "\n", attributes: typingAttributes))
                didChangeText()
            }
        }
        setSelectedRange(NSRange(location: (string as NSString).length, length: 0))
        scrollRangeToVisible(selectedRange())
        DispatchQueue.main.async { [weak self] in self?.logShiftedAncestors() }
    }

    /// Scrolls only the calculator's own scroll view: the default one also moved the notch's
    /// content, sliding the top row out of view (spec SZ-17).
    override func scrollRangeToVisible(_ range: NSRange) {
        guard let clip = enclosingScrollView?.contentView, let layout = layoutManager, let container = textContainer else { return }
        let length = (string as NSString).length
        guard length > 0 else { return clip.scroll(to: .zero) }
        layout.ensureLayout(for: container)
        var rect = layout.extraLineFragmentRect
        if range.location < length || rect.isEmpty {
            let glyph = layout.glyphIndexForCharacter(at: min(range.location, length - 1))
            rect = layout.lineFragmentRect(forGlyphAt: glyph, effectiveRange: nil)
        }
        rect.origin.y += textContainerOrigin.y
        let visible = clip.documentVisibleRect
        var top = visible.minY
        if rect.maxY + textContainerInset.height > visible.maxY {
            top = rect.maxY + textContainerInset.height - visible.height
        } else if rect.minY < visible.minY {
            top = rect.minY
        }
        guard top != visible.minY else { return }
        clip.scroll(to: NSPoint(x: visible.minX, y: max(0, top)))
        enclosingScrollView?.reflectScrolledClipView(clip)
    }

    func refreshResults() {
        resultsView.needsDisplay = true
        window?.invalidateCursorRects(for: resultsView)
    }
}

/// The result column: results in the accent colour, block sums in green, right-aligned on
/// their lines. Clicking a result copies it to the clipboard (spec SZ-9, SZ-24, SZ-33).
final class CalculatorResultsView: NSView, NSViewToolTipOwner, PanelCursorProviding {
    /// The standard blue of Wingmate's controls (spec SZ-11).
    static var resultColor: NSColor { Theme.nsBlue }

    /// On glass a lighter accent and green, so they stand out from the accent-tinted glass (spec SZ-34).
    static func resultColor(onGlass: Bool) -> NSColor { lightened(Theme.nsBlue, onGlass) }
    static func sumColor(onGlass: Bool) -> NSColor { lightened(.systemGreen, onGlass) }

    private static func lightened(_ color: NSColor, _ onGlass: Bool) -> NSColor {
        onGlass ? color.blended(withFraction: 0.4, of: .white) ?? color : color
    }

    private static let copiedText = "Copied ✓"
    private static let trailingPadding: CGFloat = 8

    weak var textView: CalculatorTextView?
    var pasteboard = NSPasteboard.general
    /// The notch's design: glass designs get the lighter colours (spec SZ-34).
    var onGlass = false {
        didSet { if onGlass != oldValue { needsDisplay = true } }
    }
    /// Line (by its vertical position) that currently shows the "copied" confirmation.
    private var copiedLineY: CGFloat?
    /// The Σ lines showing their average after an Option-click (spec SZ-28).
    private var averaged: Set<Int> = []
    private var tooltips: [NSView.ToolTipTag: String] = [:]

    override var isFlipped: Bool { true }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    /// Result rows with their line band in this view's coordinates.
    private func rows() -> [(row: CalculatorResultRow, band: NSRect)] {
        guard let textView else { return [] }
        return textView.resultRows().map { row in
            let band = NSRect(x: 0, y: row.lineRect.minY - frame.minY, width: bounds.width, height: row.lineRect.height)
            return (row, band)
        }
    }

    /// What a row shows: a Σ may show its average instead.
    private func shown(_ row: CalculatorResultRow) -> String {
        guard let block = row.block, averaged.contains(row.line), !block.isChain else { return row.text }
        return block.averageShown
    }

    override func draw(_ dirtyRect: NSRect) {
        for (row, band) in rows() where band.intersects(dirtyRect) {
            let isCopied = copiedLineY == band.minY
            let color = row.isStale ? NSColor.systemOrange
                : row.block == nil ? Self.resultColor(onGlass: onGlass) : Self.sumColor(onGlass: onGlass)
            let attributes: [NSAttributedString.Key: Any] = [
                .font: NSFont.monospacedDigitSystemFont(ofSize: isCopied ? 12 : 14, weight: .semibold),
                .foregroundColor: isCopied ? NSColor.white.withAlphaComponent(0.8) : color
            ]
            let text = (isCopied ? Self.copiedText : shown(row)) as NSString
            let size = text.size(withAttributes: attributes)
            let font = attributes[.font] as? NSFont ?? NSFont.systemFont(ofSize: 14)
            // On the line's baseline, like the text beside it (flipped: draw(at:) takes the top).
            let point = NSPoint(
                x: bounds.maxX - Self.trailingPadding - size.width,
                y: row.baseline - frame.minY - font.ascender
            )
            text.draw(at: point, withAttributes: attributes)
        }
    }

    /// Only result rows take clicks; elsewhere the click goes to the text.
    override func hitTest(_ point: NSPoint) -> NSView? {
        guard let superview else { return nil }
        let local = convert(point, from: superview)
        return rows().contains { $0.band.contains(local) } ? self : nil
    }

    override func mouseDown(with event: NSEvent) {
        let point = convert(event.locationInWindow, from: nil)
        if event.modifierFlags.contains(.option) {
            toggleAverage(at: point)
        } else {
            copyResult(at: point)
        }
    }

    /// Option-click on a Σ switches between the sum and the average (spec SZ-28).
    func toggleAverage(at point: NSPoint) {
        guard let hit = rows().first(where: { $0.band.contains(point) }), let block = hit.row.block, !block.isChain else { return }
        if averaged.remove(hit.row.line) == nil { averaged.insert(hit.row.line) }
        needsDisplay = true
    }

    /// The pointing hand over a result row: the panel's cursor owner asks (spec D-37).
    func panelCursor(at point: NSPoint) -> NSCursor? {
        rows().contains { $0.band.contains(point) } ? .pointingHand : nil
    }

    override func resetCursorRects() {
        removeAllToolTips()
        tooltips = [:]
        for (row, band) in rows() {
            addCursorRect(band, cursor: .pointingHand)
            if let block = row.block, !block.isChain {
                let tag = addToolTip(band, owner: self, userData: nil)
                tooltips[tag] = block.statistics + "\n⌥-click: sum ⇄ average"
            } else if let note = row.note {
                tooltips[addToolTip(band, owner: self, userData: nil)] = note
            }
        }
    }

    func view(_ view: NSView, stringForToolTip tag: NSView.ToolTipTag, point: NSPoint, userData data: UnsafeMutableRawPointer?) -> String {
        tooltips[tag] ?? ""
    }

    /// Copies the result on the clicked line; returns whether there was one.
    @discardableResult
    func copyResult(at point: NSPoint) -> Bool {
        guard let hit = rows().first(where: { $0.band.contains(point) }) else { return false }
        pasteboard.clearContents()
        let value = shown(hit.row).trimmingCharacters(in: CharacterSet(charactersIn: "Σ=⌀ "))
        pasteboard.setString(Self.clipboardText(for: value), forType: .string)

        let lineY = hit.band.minY
        copiedLineY = lineY
        needsDisplay = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) { [weak self] in
            guard let self, self.copiedLineY == lineY else { return }
            self.copiedLineY = nil
            self.needsDisplay = true
        }
        return true
    }

    /// The number as shown, without the thousands separators: "1 524,5" → "1524,5".
    static func clipboardText(for result: String) -> String {
        // A currency result goes without its code (spec SZ-40).
        result.replacingOccurrences(of: "\u{00A0}", with: "")
            .replacingOccurrences(of: #"\s[A-Z]{3}$"#, with: "", options: .regularExpression)
    }
}
