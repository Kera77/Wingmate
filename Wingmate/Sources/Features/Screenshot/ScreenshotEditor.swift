import AppKit
import ImageIO
import Observation

/// The open shot in the editor (spec SH-7…SH-10): its annotations and crop, undo and redo, and
/// writing the result back to the file.
@MainActor
@Observable
final class ScreenshotEditor {
    let url: URL
    let image: CGImage
    private(set) var annotations: [Annotation] = []
    private(set) var crop: CGRect?
    /// The tool last used is the first one next time (spec SH-34).
    var tool: EditorTool {
        didSet { if tool != oldValue, !tool.isAction { defaults.set(tool.rawValue, forKey: Self.lastToolKey) } }
    }
    static let lastToolKey = "screenshotEditorLastTool"
    /// Where the last tool is kept; tests use their own.
    @ObservationIgnored private let defaults: UserDefaults
    /// Points per pixel of the display it opens on, for its size in the notch (spec SH-35).
    @ObservationIgnored var displayScale: CGFloat = 2
    /// How wide the toolbar is with these tools: the notch is never narrower (spec SH-35).
    @ObservationIgnored let toolbarWidth: CGFloat
    var color: NSColor = EditorColor.red.nsColor
    /// Redact is looking for text (spec SH-20).
    private(set) var isRedacting = false
    /// 0, 1, 2: thin, medium, thick.
    var widthLevel = 1
    /// Being drawn right now.
    var draft: Annotation?
    var cropDraft: CGRect?
    /// Where a text is being typed, in image pixels.
    var textAnchor: CGPoint?
    var typedText = ""
    private(set) var message: String?
    /// Where copies go; tests use their own so they never touch the owner's clipboard.
    @ObservationIgnored var pasteboard = NSPasteboard.general

    /// Observed, so the undo and redo buttons (and ⌘Z) turn on as soon as there is a step;
    /// ignored, they stayed disabled for good (spec SH-31). A crop is a step too.
    private var undoStack: [(annotations: [Annotation], crop: CGRect?)] = []
    private var redoStack: [(annotations: [Annotation], crop: CGRect?)] = []
    /// The filtered copies Pixelate and Blur cut from (spec SH-18).
    @ObservationIgnored private(set) lazy var effects = AnnotationEffects(image: image)

    init?(url: URL, tools: [EditorTool], defaults: UserDefaults = .standard) {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let image = CGImageSourceCreateImageAtIndex(source, 0, nil)
        else { return nil }
        self.url = url
        self.image = image
        self.defaults = defaults
        tool = Self.firstTool(among: tools, last: defaults.string(forKey: Self.lastToolKey))
        toolbarWidth = EditorToolbarMetrics.width(tools: tools)
    }

    /// The tool used last time, if it is still in the toolbar; else the first drawing tool (spec SH-34).
    nonisolated static func firstTool(among tools: [EditorTool], last: String?) -> EditorTool {
        if let last = last.flatMap(EditorTool.init(rawValue:)), !last.isAction, tools.contains(last) { return last }
        return tools.first { !$0.isAction } ?? .arrow
    }

    /// The notch's size for the shot (spec SH-35): the shot at its own size (as on the display),
    /// the toolbar above it and the margins; never narrower than the toolbar, never larger than `limit`.
    func notchSize(notchHeight: CGFloat, limit: CGSize) -> CGSize {
        let scale = max(displayScale, 1)
        let shot = CGSize(width: visibleRect.width / scale, height: visibleRect.height / scale)
        let chrome = EditorToolbarMetrics.self
        let width = max(toolbarWidth, shot.width) + 2 * chrome.sideMargin
        let height = max(notchHeight - 6, 0) + chrome.toolbarBlock + max(shot.height, chrome.minShotHeight) + chrome.bottomMargin
        return CGSize(width: min(width, limit.width), height: min(height, limit.height))
    }

    var canUndo: Bool { !undoStack.isEmpty }
    var canRedo: Bool { !redoStack.isEmpty }
    var hasChanges: Bool { !annotations.isEmpty || crop != nil }

    /// The part shown and saved.
    var visibleRect: CGRect { crop ?? CGRect(x: 0, y: 0, width: image.width, height: image.height) }

    /// Line widths grow with the image, so they look alike on small and large shots.
    var lineWidth: CGFloat {
        let unit = min(max(CGFloat(max(image.width, image.height)) / 1000, 1), 4)
        return [2, 4, 7][min(max(widthLevel, 0), 2)] * unit
    }

    /// The blur's radius for the width picker: the middle (default) is already strong (spec SH-18).
    var blurRadius: CGFloat {
        let unit = min(max(CGFloat(max(image.width, image.height)) / 1000, 1), 4)
        return [8, 14, 22][min(max(widthLevel, 0), 2)] * unit
    }

    var nextCounter: Int {
        annotations.reduce(1) { count, item in if case .counter = item.shape { count + 1 } else { count } }
    }

    // MARK: - Drawing

    /// A drag in image pixels: the shape follows it until the mouse is let go.
    func drag(from start: CGPoint, to end: CGPoint) {
        let width = lineWidth
        switch tool {
        case .arrow: draft = Annotation(shape: .arrow(start, end), color: color, width: width)
        case .line: draft = Annotation(shape: .line(start, end), color: color, width: width)
        case .rectangle: draft = Annotation(shape: .rectangle(Annotation.rect(start, end)), color: color, width: width)
        case .ellipse: draft = Annotation(shape: .ellipse(Annotation.rect(start, end)), color: color, width: width)
        case .pixelate: draft = Annotation(shape: .pixelate(Annotation.rect(start, end)), color: color, width: width)
        case .blur: draft = Annotation(shape: .blur(Annotation.rect(start, end)), color: color, width: blurRadius)
        case .magnifier:
            // A circle from its centre out to the pointer (spec SH-21).
            let radius = hypot(end.x - start.x, end.y - start.y)
            let rect = CGRect(x: start.x - radius, y: start.y - radius, width: radius * 2, height: radius * 2)
            draft = Annotation(shape: .magnifier(rect), color: color, width: width)
        case .pencil, .highlighter: extendStroke(to: end, from: start)
        case .crop: cropDraft = Annotation.rect(start, end).intersection(CGRect(x: 0, y: 0, width: image.width, height: image.height))
        case .counter, .text, .copy, .save, .redact: break
        }
    }

    private func extendStroke(to point: CGPoint, from start: CGPoint) {
        if case .pencil(let points)? = draft?.shape {
            draft?.shape = .pencil(points + [point])
        } else if case .highlighter(let points)? = draft?.shape {
            draft?.shape = .highlighter(points + [point])
        } else {
            let points = [start, point]
            draft = Annotation(shape: tool == .pencil ? .pencil(points) : .highlighter(points), color: color, width: lineWidth)
        }
    }

    func endDrag(at end: CGPoint, start: CGPoint) {
        let moved = hypot(end.x - start.x, end.y - start.y) > 3
        switch tool {
        case .counter:
            add(Annotation(shape: .counter(end, nextCounter), color: color, width: lineWidth))
        case .text:
            textAnchor = end
            typedText = ""
        case .crop:
            if let cropDraft, cropDraft.width > 8, cropDraft.height > 8 { record { crop = cropDraft.integral } }
            cropDraft = nil
        default:
            if let draft, moved { add(draft) }
        }
        draft = nil
    }

    func commitText() {
        let text = typedText.trimmingCharacters(in: .whitespacesAndNewlines)
        if let anchor = textAnchor, !text.isEmpty {
            add(Annotation(shape: .text(anchor, text), color: color, width: lineWidth))
        }
        textAnchor = nil
        typedText = ""
    }

    private func add(_ annotation: Annotation) {
        RecentEditorColors.remember(annotation.color)
        record { annotations.append(annotation) }
    }

    /// Blurs every e-mail address, phone or card number, IBAN, IP address and token found on the
    /// shot, as one step to undo (spec SH-20).
    func redact() async {
        guard !isRedacting else { return }
        isRedacting = true
        let boxes = await SensitiveText.boxes(in: image)
        isRedacting = false
        guard !boxes.isEmpty else { return flash("Nothing sensitive found") }
        let radius = blurRadius
        record { annotations += boxes.map { Annotation(shape: .blur($0), color: color, width: radius) } }
        flash(boxes.count == 1 ? "1 item hidden" : "\(boxes.count) items hidden")
    }

    private func record(_ change: () -> Void) {
        undoStack.append((annotations, crop))
        redoStack = []
        change()
    }

    func undo() {
        guard let last = undoStack.popLast() else { return }
        redoStack.append((annotations, crop))
        annotations = last.annotations
        crop = last.crop
    }

    func redo() {
        guard let next = redoStack.popLast() else { return }
        undoStack.append((annotations, crop))
        annotations = next.annotations
        crop = next.crop
    }

    // MARK: - Result (spec SH-9)

    func rendered() -> CGImage? {
        AnnotationRenderer.render(image, annotations: annotations, crop: crop, effects: effects)
    }

    func copy() {
        guard let result = rendered() else { return }
        ScreenshotFiles.copy(result, file: nil, to: pasteboard)
        flash("Copied")
    }

    /// Overwrites the file and puts the result on the clipboard.
    @discardableResult
    func save() -> Bool {
        commitText()
        guard let result = rendered(), ScreenshotFiles.save(result, to: url) else {
            flash("Couldn't save")
            return false
        }
        ScreenshotFiles.copy(result, file: url, to: pasteboard)
        flash("Saved")
        return true
    }

    private func flash(_ text: String) {
        message = text
        Task { [weak self] in
            try? await Task.sleep(for: .seconds(1.5))
            if self?.message == text { self?.message = nil }
        }
    }
}
