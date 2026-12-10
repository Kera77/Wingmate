import AppKit
import SwiftUI

/// While a tray file is dragged out, the open panel grows a little on both sides: Convert on the
/// left, AirDrop on the right; over either, both open wide (spec FT-29).
@MainActor
@Observable
final class TrayDragSides {
    static let shared = TrayDragSides()

    enum Side { case convert, airDrop }

    /// The tray file being dragged; nil when no drag runs.
    private(set) var file: URL?
    private(set) var hovered: Side?
    /// The format tile under the pointer on the Convert side.
    var targetedFormat: FileConversion.Target?

    static let narrow: CGFloat = 44
    static let wide: CGFloat = 170

    /// What each side adds to the panel's width.
    var sideWidth: CGFloat { file == nil ? 0 : hovered == nil ? Self.narrow : Self.wide }

    /// The strips' content is sliding back into the panel; the glass shrinks after it (spec FT-35).
    private(set) var isClosing = false

    func began(_ url: URL) {
        isClosing = false
        atOnce { file = url }
    }

    /// Closes like it opened, in reverse: the content slides back into the panel, then the glass
    /// takes its size at once (spec FT-35).
    func ended() {
        guard file != nil else { return }
        isClosing = true
        DispatchQueue.main.asyncAfter(deadline: .now() + TrayDragSideView.duration) { [self] in
            guard isClosing else { return }
            isClosing = false
            atOnce {
                file = nil
                hovered = nil
                targetedFormat = nil
            }
        }
    }

    func hover(_ side: Side?) {
        guard hovered != side, !isClosing else { return }
        atOnce { hovered = side }
        if side != .convert { targetedFormat = nil }
    }

    /// The panel takes its new width without animating: the system draws the glass darker for as
    /// long as its size animates (spec FT-33, R-35).
    private func atOnce(_ change: () -> Void) {
        var transaction = Transaction(animation: nil)
        transaction.disablesAnimations = true
        withTransaction(transaction, change)
    }
}

/// One side strip: a narrow icon, or opened wide (spec FT-29).
struct TrayDragSideView: View {
    let side: TrayDragSides.Side
    let store: TrayStore
    let airDrop: ([URL]) -> Void

    private var sides: TrayDragSides { .shared }
    /// Follows the strip's state with a short animation of its own: the glass takes its size at
    /// once (spec FT-33), the strip's content slides out from the panel and opens softly (spec FT-34).
    @State private var isOpen = false
    @State private var isShown = false
    private var isOver: Bool { sides.hovered == side }
    private var formats: [FileConversion.Target] { sides.file.map(FileConversion.targets(for:)) ?? [] }

    var body: some View {
        GeometryReader { proxy in
            content(height: proxy.size.height)
                .frame(width: proxy.size.width, height: proxy.size.height)
                .contentShape(Rectangle())
                .onDrop(of: [.fileURL], delegate: SideDrop(side: side, formats: formats, height: proxy.size.height, perform: perform))
        }
        .padding(6)
        .opacity(isShown ? 1 : 0)
        .scaleEffect(x: isShown ? 1 : 0.6, anchor: side == .convert ? .trailing : .leading)
        .onAppear { withAnimation(Self.motion) { isShown = true } }
        .onChange(of: sides.hovered != nil) { _, open in withAnimation(Self.motion) { isOpen = open } }
        .onChange(of: sides.isClosing) { _, closing in
            withAnimation(closing ? Self.closing : Self.motion) {
                isShown = !closing
                if closing { isOpen = false }
            }
        }
    }

    static let duration = 0.22
    private static let motion = Animation.easeOut(duration: duration)
    /// A little quicker than the timer, so the content is in before the glass shrinks (spec FT-35).
    private static let closing = Animation.easeIn(duration: duration * 0.9)

    @ViewBuilder
    private func content(height: CGFloat) -> some View {
        if side == .airDrop {
            box(isOver: isOver) {
                VStack(spacing: 6) {
                    Image(systemName: "dot.radiowaves.left.and.right").font(.notch(size: isOpen ? 28 : 16, weight: .semibold))
                    if isOpen { Text("AirDrop").font(.notch(size: 13, weight: .semibold)) }
                }
            }
        } else {
            // Both stay, one fades into the other, and the open list keeps its full width while the
            // strip grows, so it opens smoothly like AirDrop (spec FT-31).
            box(isOver: false) {
                Image(systemName: "arrow.triangle.2.circlepath").font(.notch(size: 16, weight: .semibold))
            }
            .opacity(isOpen ? 0 : 1)
            .overlay(alignment: .trailing) {
                formatList(height: height)
                    .frame(width: TrayDragSides.wide - 12)
                    .opacity(isOpen ? 1 : 0)
            }
            .clipped()
        }
    }

    @ViewBuilder
    private func formatList(height: CGFloat) -> some View {
        if formats.isEmpty {
            box(isOver: false) {
                Text("No formats").font(.notch(size: 12, weight: .semibold)).foregroundStyle(Color.white.level(0.5))
            }
        } else {
            // No gap between the tiles: the pointer is always over one (spec FT-29).
            VStack(spacing: 0) {
                ForEach(formats, id: \.self) { format in
                    box(isOver: sides.targetedFormat == format) {
                        Text(format.title).font(.notch(size: 12, weight: .semibold)).lineLimit(1)
                    }
                    .padding(.vertical, 2)
                    .frame(height: (height / CGFloat(formats.count)).rounded(.down))
                }
            }
            .frame(maxHeight: .infinity, alignment: .top)
        }
    }

    private func box<Label: View>(isOver: Bool, @ViewBuilder label: () -> Label) -> some View {
        let shape = RoundedRectangle(cornerRadius: AppleStyle.corner(10), style: .continuous)
        return label()
            .foregroundStyle(Color.white.level(isOver ? 1 : 0.8))
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(shape.fill(Color.white.level(isOver ? 0.2 : 0.08)))
            .overlay(shape.strokeBorder(Color.white.level(isOver ? 0.7 : 0.22), style: StrokeStyle(lineWidth: 1, dash: [4, 3])))
    }

    private func perform(_ format: FileConversion.Target?) {
        guard let file = sides.file else { return }
        // After the drop has finished: acting inside it left the system's drag hanging (spec FT-3b).
        DispatchQueue.main.async {
            if side == .airDrop {
                airDrop([file])
            } else if let format {
                store.fileActions.convert(file, to: format, store: store)
            }
        }
    }
}

/// The strip's drop: which side is hovered, which format tile, and the drop itself.
private struct SideDrop: DropDelegate {
    let side: TrayDragSides.Side
    let formats: [FileConversion.Target]
    let height: CGFloat
    let perform: (FileConversion.Target?) -> Void

    @MainActor private var sides: TrayDragSides { .shared }

    @MainActor
    private func format(at location: CGPoint) -> FileConversion.Target? {
        guard side == .convert, sides.hovered == .convert, !formats.isEmpty, height > 0 else { return nil }
        let index = Int(location.y / (height / CGFloat(formats.count)))
        return formats.indices.contains(index) ? formats[index] : nil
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
        guard side == .airDrop || format != nil else { return false }
        perform(format)
        return true
    }
}
