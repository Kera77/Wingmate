import AppKit
import SwiftUI

/// While a tray file is dragged out, the open panel grows a little on both sides: Convert on the
/// left, AirDrop on the right; the one under the file opens wide
/// (spec FT-29, FT-60). Under the module a delete strip opens the same way, downwards (spec FT-61).
@MainActor
@Observable
final class TrayDragSides {
    static let shared = TrayDragSides()

    enum Side: CaseIterable { case convert, airDrop, delete }

    /// The tray files being dragged; none when no drag runs.
    private(set) var files: [URL] = []
    var file: URL? { files.first }
    private(set) var hovered: Side?
    /// The format tile under the pointer on the Convert side.
    var targetedFormat: FileConversion.Target?

    static let narrow: CGFloat = 44
    static let wide: CGFloat = 170
    /// The delete strip's height with the file over it.
    static let tall: CGFloat = 84

    /// The formats every dragged file converts to.
    private(set) var formats: [FileConversion.Target] = []
    /// What each strip adds to the panel now. The glass, the box and its label all follow this one
    /// number, so they move together (spec FT-62).
    private(set) var sizes: [Side: CGFloat] = [:]
    /// The drag is over: the strips shrink away, then the file goes (spec FT-35).
    private(set) var isClosing = false

    @ObservationIgnored private var motions: [Side: StripMotion] = [:]
    @ObservationIgnored private var ticker: FrameTicker?

    func size(of side: Side) -> CGFloat { sizes[side] ?? 0 }

    /// How far a strip reaches into the page's own margin (20 pt at the sides, 12 at the bottom), so
    /// 8 pt of glass is left outside its box all round (spec FT-63).
    func reach(of side: Side) -> CGFloat {
        ((side == .delete ? 10 : Self.sideReach) * min(size(of: side) / Self.narrow, 1)).rounded()
    }

    static let sideReach: CGFloat = 18

    /// What a strip adds to the panel: its size without what it takes from the margin.
    func added(by side: Side) -> CGFloat { size(of: side) - reach(of: side) }

    /// The large Tray's one column on the right, Convert over AirDrop. Moving from one to the other, what
    /// one gives up the other takes, so the column stays wide (spec FT-64).
    var columnSize: CGFloat {
        let (convert, airDrop) = (size(of: .convert), size(of: .airDrop))
        return min(max(convert, airDrop, convert + airDrop - Self.narrow), Self.wide)
    }

    /// What the column adds to the panel.
    var columnAdded: CGFloat { columnSize - reach(of: .airDrop) }

    /// How far a strip has opened from its narrow size, 0…1.
    func openness(of side: Side) -> CGFloat {
        let open = side == .delete ? Self.tall : Self.wide
        return min(max((size(of: side) - Self.narrow) / (open - Self.narrow), 0), 1)
    }

    /// Where a strip is heading: only the one under the file opens wide (spec FT-60).
    func target(of side: Side) -> CGFloat {
        if file == nil || isClosing { return 0 }
        return hovered != side ? Self.narrow : side == .delete ? Self.tall : Self.wide
    }

    func began(_ urls: [URL]) {
        isClosing = false
        hovered = nil
        let common = urls.dropFirst().map { FileConversion.targets(for: $0) }
        formats = (urls.first.map { FileConversion.targets(for: $0) } ?? []).filter { format in common.allSatisfy { $0.contains(format) } }
        files = urls
        move()
    }

    func ended() {
        guard file != nil else { return }
        isClosing = true
        move()
    }

    func hover(_ side: Side?) {
        guard hovered != side, !isClosing else { return }
        hovered = side
        if side != .convert { targetedFormat = nil }
        move()
    }

    private func move() {
        if AppleStyle.reducesMotion { return step(by: 10) }
        guard ticker == nil else { return }
        ticker = FrameTicker { [weak self] time in self?.step(by: time) }
        // No display to follow: at once.
        if ticker == nil { step(by: 10) }
    }

    /// One frame. Sizes are set without SwiftUI's animation: the system draws the glass darker for
    /// as long as its size animates (spec FT-33, R-35).
    func step(by time: TimeInterval) {
        var moving = false
        var next: [Side: CGFloat] = [:]
        for side in Side.allCases {
            var motion = motions[side] ?? StripMotion()
            if motion.step(to: target(of: side), by: time) { moving = true }
            motions[side] = motion
            next[side] = motion.size.rounded()
        }
        var transaction = Transaction(animation: nil)
        transaction.disablesAnimations = true
        withTransaction(transaction) {
            if next != sizes { sizes = next }
            guard !moving else { return }
            ticker?.stop()
            ticker = nil
            guard isClosing else { return }
            isClosing = false
            files = []
            hovered = nil
            targetedFormat = nil
        }
    }
}

/// A strip's size on a spring without overshoot; a new target mid-way turns it smoothly. Every way
/// takes the same time with the same curve, however long it is (spec FT-62).
struct StripMotion {
    private(set) var size: CGFloat = 0
    private var speed: CGFloat = 0
    private var target: CGFloat = 0
    /// The whole way to the target, from where it was set.
    private var way: CGFloat = 0
    private static let stiffness: CGFloat = 20
    /// The spring alone creeps through its last points, which looks like a second, late opening: over
    /// the last quarter of the way it goes at least this many ways per second.
    private static let landing: (share: CGFloat, speed: CGFloat) = (0.25, 4)

    /// False once it has arrived.
    mutating func step(to target: CGFloat, by time: TimeInterval) -> Bool {
        if target != self.target {
            self.target = target
            way = abs(size - target)
        }
        let time = CGFloat(time)
        let distance = size - target
        let pull = speed + Self.stiffness * distance
        let decay = exp(-Self.stiffness * time)
        var left = (distance + pull * time) * decay
        speed = (speed - Self.stiffness * pull * time) * decay
        if abs(distance) <= Self.landing.share * way {
            let most = max(abs(distance) - Self.landing.speed * way * time, 0)
            if abs(left) > most { left = distance < 0 ? -most : most }
        }
        // There, or past it.
        guard abs(left) < 0.3 || left * distance < 0 else {
            size = target + left
            return true
        }
        size = target
        speed = 0
        return false
    }
}

/// Calls back on every frame of the display, during a drag too.
@MainActor
private final class FrameTicker: NSObject {
    private var link: CADisplayLink?
    private var last: CFTimeInterval?
    private let tick: (TimeInterval) -> Void

    init?(tick: @escaping (TimeInterval) -> Void) {
        self.tick = tick
        super.init()
        guard let link = NSScreen.main?.displayLink(target: self, selector: #selector(frame)) else { return nil }
        self.link = link
        link.add(to: .main, forMode: .common)
    }

    func stop() { link?.invalidate() }

    @objc private func frame(_ link: CADisplayLink) {
        // A late frame does not jump far ahead.
        let time = min(last.map { link.targetTimestamp - $0 } ?? link.duration, 1.0 / 20)
        last = link.targetTimestamp
        tick(time)
    }
}

/// The module with its strips. Only this follows the strips' sizes: the module beside them is not
/// built again on every frame (spec FT-62).
struct TrayDragFrame<Module: View>: View {
    let store: TrayStore
    /// The large Tray: Convert and AirDrop under each other on the right (spec FT-64), not on two sides.
    let isLarge: Bool
    var airDrop: ([URL]) -> Void = { _ in }
    @ViewBuilder let module: Module

    private var sides: TrayDragSides { .shared }

    var body: some View {
        HStack(spacing: 0) {
            if !isLarge, sides.file != nil {
                TrayDragSideView(side: .convert, store: store).frame(width: sides.size(of: .convert)).clipped()
            }
            VStack(spacing: 0) {
                module
                if sides.file != nil {
                    TrayDragSideView(side: .delete, store: store).frame(height: sides.size(of: .delete)).clipped()
                        // With no strip on its left, it reaches into that margin too.
                        .padding(.leading, isLarge ? -TrayDragSides.sideReach : 0)
                }
            }
            if sides.file != nil {
                VStack(spacing: 0) {
                    if isLarge { TrayDragSideView(side: .convert, store: store) }
                    TrayDragSideView(side: .airDrop, store: store, airDrop: airDrop)
                }
                .frame(width: isLarge ? sides.columnSize : sides.size(of: .airDrop)).clipped()
            }
        }
        .padding(.leading, isLarge ? 0 : -sides.reach(of: .convert))
        .padding(.trailing, -sides.reach(of: .airDrop))
        .padding(.bottom, -sides.reach(of: .delete))
    }
}

/// One side strip: a narrow icon, or opened wide (spec FT-29).
struct TrayDragSideView: View {
    let side: TrayDragSides.Side
    let store: TrayStore
    var airDrop: ([URL]) -> Void = { _ in }

    /// Around the box.
    static let gap: CGFloat = 6
    /// Kept from the drag's start: the file may be gone while the strip closes.
    @State private var title = ""

    private var sides: TrayDragSides { .shared }
    private var openness: CGFloat { sides.openness(of: side) }
    /// The label comes in once half open and is gone by half closed, never outside its box (spec FT-62).
    private var labelOpacity: CGFloat { max(openness * 2 - 1, 0) }

    var body: some View {
        GeometryReader { proxy in
            let height = max(proxy.size.height - 2 * Self.gap, 0)
            content(height: height)
                .frame(width: max(proxy.size.width - 2 * Self.gap, 0), height: height)
                .padding(Self.gap)
                // The gap around the box takes the file too: between Convert and AirDrop under each
                // other the column would start closing (spec FT-64).
                .contentShape(Rectangle())
                .onDrop(of: [.fileURL], delegate: SideDrop(side: side, height: height, perform: perform))
        }
        .opacity(min(sides.size(of: side) / TrayDragSides.narrow, 1))
        .onChange(of: sides.file, initial: true) { _, file in
            if let file { title = side == .airDrop ? "AirDrop" : store.deleteTitle(dragging: file) }
        }
    }

    @ViewBuilder
    private func content(height: CGFloat) -> some View {
        if side != .convert {
            box(lit: openness) {
                VStack(spacing: 6 * openness) {
                    Image(systemName: side == .airDrop ? "dot.radiowaves.left.and.right" : "trash")
                        .font(.notch(size: 16 + 12 * openness, weight: .semibold))
                    Text(title)
                        .font(.notch(size: 13, weight: .semibold))
                        .fixedSize()
                        .frame(width: 0, height: 18 * openness)
                        .opacity(labelOpacity)
                }
            }
        } else {
            // The icon goes before the formats come, both inside the growing box (spec FT-31, FT-62).
            ZStack {
                box(lit: 0) {
                    Image(systemName: "arrow.triangle.2.circlepath").font(.notch(size: 16, weight: .semibold))
                }
                .opacity(1 - min(openness * 2, 1))
                formatList(height: height).opacity(labelOpacity)
            }
        }
    }

    @ViewBuilder
    private func formatList(height: CGFloat) -> some View {
        let formats = sides.formats
        if formats.isEmpty {
            box(lit: 0) {
                Text("No formats").font(.notch(size: 12, weight: .semibold)).foregroundStyle(Color.white.level(0.5))
                    .fixedSize().frame(width: 0)
            }
        } else {
            // No gap between the tiles: the pointer is always over one (spec FT-29).
            VStack(spacing: 0) {
                ForEach(formats, id: \.self) { format in
                    box(lit: sides.targetedFormat == format ? 1 : 0) {
                        Text(format.title).font(.notch(size: 12, weight: .semibold)).fixedSize().frame(width: 0)
                    }
                    .padding(.vertical, 2)
                    .frame(height: (height / CGFloat(formats.count)).rounded(.down))
                }
            }
            .frame(maxHeight: .infinity, alignment: .top)
        }
    }

    /// The label takes no width of its own and is cut at the box's edge, so it never stands outside it.
    private func box<Label: View>(lit: CGFloat, @ViewBuilder label: () -> Label) -> some View {
        let shape = RoundedRectangle(cornerRadius: AppleStyle.corner(10), style: .continuous)
        return label()
            .foregroundStyle(Color.white.level(0.8 + 0.2 * lit))
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(shape.fill(Color.white.level(0.08 + 0.12 * lit)))
            .clipShape(shape)
            .overlay(shape.strokeBorder(Color.white.level(0.22 + 0.48 * lit), style: StrokeStyle(lineWidth: 1, dash: [4, 3])))
    }

    private func perform(_ format: FileConversion.Target?) {
        let files = sides.files
        guard let file = files.first else { return }
        // After the drop has finished: acting inside it left the system's drag hanging (spec FT-3b).
        DispatchQueue.main.async {
            if side == .airDrop {
                airDrop(files)
            } else if side == .delete {
                store.delete(dragging: file)
            } else if let format {
                store.fileActions.convert(files, to: format, store: store)
            }
        }
    }
}

/// The strip's drop: which side is hovered, which format tile, and the drop itself.
private struct SideDrop: DropDelegate {
    let side: TrayDragSides.Side
    let height: CGFloat
    let perform: (FileConversion.Target?) -> Void

    @MainActor private var sides: TrayDragSides { .shared }

    @MainActor
    private func format(at location: CGPoint) -> FileConversion.Target? {
        let formats = sides.formats
        guard side == .convert, sides.hovered == .convert, !formats.isEmpty, height > 0 else { return nil }
        let index = Int((location.y - TrayDragSideView.gap) / (height / CGFloat(formats.count)))
        return formats[min(max(index, 0), formats.count - 1)]
    }

    @MainActor func validateDrop(info: DropInfo) -> Bool { sides.file != nil }

    @MainActor func dropEntered(info: DropInfo) { sides.hover(side) }

    @MainActor func dropUpdated(info: DropInfo) -> DropProposal? {
        let format = format(at: info.location)
        if sides.targetedFormat != format { sides.targetedFormat = format }
        return DropProposal(operation: .copy)
    }

    @MainActor func dropExited(info: DropInfo) {
        if sides.hovered == side { sides.hover(nil) }
    }

    @MainActor func performDrop(info: DropInfo) -> Bool {
        let format = format(at: info.location)
        guard side != .convert || format != nil else { return false }
        perform(format)
        return true
    }
}
