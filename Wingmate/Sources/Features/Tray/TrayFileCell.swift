import AppKit
import SwiftUI
import UniformTypeIdentifiers

/// A file: its icon and name; drag it out, double-click opens it.
struct TrayFileCell: View {
    let url: URL
    var isChosen = false
    /// One line with a small icon (list), or a tile.
    var isRow = false
    /// The large list's columns and the row's details; the space before the cell (spec FT-50, FT-53).
    var columns: TrayColumns?
    var details: TrayBrowserEntry?
    var lead: CGFloat = 0
    /// The grid's width; 0 when unknown.
    var gridWidth: CGFloat = 0
    /// Dragged out, the file moves (a tray file) or is copied (an attached folder's).
    var move = false
    /// Renaming in place under the icon (spec FT-27).
    var actions: TrayFileActions?
    /// Where the icon rises from while renaming (spec FT-30).
    var renameSpace: Namespace.ID?
    var moved: @MainActor () -> Void = {}
    /// What a double click does instead of opening the file.
    var open: (() -> Void)?
    var choose: () -> Void = {}
    var hovered: () -> Void = {}
    @State private var isHovering = false
    /// The tile's place in the grid, so its full name can be moved inside the grid (spec FT-11d).
    @State private var frameInGrid: CGRect = .zero

    static let gridSpace = "trayGrid"
    private static let nameWidth: CGFloat = 150
    private static var pop: Animation { Motion.quick }

    var body: some View {
        content
            .padding(4)
            .background(
                RoundedRectangle(cornerRadius: AppleStyle.corner(8), style: .continuous)
                    // In the grid the hovered file is the chosen one (spec FT-8c): only its icon grows, no grey (spec FT-19).
                    .fill(Color.white.level(isChosen && isRow ? 0.16 : 0))
            )
            // A tile shows its whole name while the mouse is over it (spec FT-11c, FT-11d).
            .overlay(alignment: .top) {
                if isHovering && !isRow && !isRenaming && !isDragging {
                    fullName
                        .transition(
                            .asymmetric(
                                insertion: .scale(scale: 0.85, anchor: .top).combined(with: .opacity).combined(with: .offset(y: -6)),
                                removal: .opacity
                            )
                        )
                }
            }
            .contentShape(Rectangle())
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .named(Self.gridSpace)) } action: { frameInGrid = $0 }
            // Dragged out as the file itself, into Finder, a browser or web mail (spec FT-12, FT-20).
            .overlay {
                // The name field takes the clicks while it is edited.
                if !isRenaming {
                    TrayDragSource(url: url, move: move, moved: moved) { clicks in
                        if clicks >= 2 {
                            if let open { open() } else { NSWorkspace.shared.open(url) }
                        } else {
                            choose()
                        }
                    }
                }
            }
            .help(url.path)
            .onHover { hovering in
                // While a file is dragged nothing it passes over lights up or names itself (spec FT-32).
                let hovering = hovering && !isDragging && NSEvent.pressedMouseButtons == 0
                withAnimation(Self.pop) { isHovering = hovering }
                if hovering { hovered() }
            }
            .zIndex(isHovering ? 1 : 0)
    }

    private var isDragging: Bool { TrayDragSides.shared.file != nil }

    private var isRenaming: Bool { actions?.state == .renaming(url) }

    private func name(size: CGFloat, weight: Font.Weight, lines: Int) -> some View {
        Text(url.lastPathComponent)
            .font(.notch(size: size, weight: weight))
            .foregroundStyle(.white)
            .lineLimit(lines)
            .truncationMode(.middle)
    }

    /// The file's icon; while it is renamed it is up in the card instead (spec FT-30).
    @ViewBuilder private func iconView(side: CGFloat) -> some View {
        let icon = Image(nsImage: TrayIcons.icon(for: url)).resizable().scaledToFit()
        if isRenaming {
            Color.clear.frame(width: side, height: side)
        } else if let renameSpace {
            icon.frame(width: side, height: side).matchedGeometryEffect(id: url, in: renameSpace)
        } else {
            icon.frame(width: side, height: side)
        }
    }

    private func detail(_ text: String) -> some View {
        Text(text)
            .font(.notch(size: 11))
            .foregroundStyle(Color.white.level(0.55))
            .lineLimit(1)
            .padding(.horizontal, 6)
    }

    /// How far the name moves sideways so it stays inside the grid at the left and right edges.
    private var nameShift: CGFloat {
        guard gridWidth > Self.nameWidth else { return 0 }
        let left = frameInGrid.midX - Self.nameWidth / 2
        return min(max(left, 0), gridWidth - Self.nameWidth) - left
    }

    private var fullName: some View {
        Text(url.lastPathComponent)
            .font(.notch(size: 11, weight: .medium))
            .foregroundStyle(Color.white.level(0.9))
            .multilineTextAlignment(.center)
            .lineLimit(5)
            .frame(width: Self.nameWidth - 16)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
            .background {
                RoundedRectangle(cornerRadius: AppleStyle.corner(9), style: .continuous)
                    // A soft frosted card like the app's other cards, not a dark box (spec FT-17, FT-18).
                    .fill(.ultraThinMaterial)
                    .overlay(
                        RoundedRectangle(cornerRadius: AppleStyle.corner(9), style: .continuous)
                            .fill(Color.white.opacity(0.1))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: AppleStyle.corner(9), style: .continuous)
                            .strokeBorder(Color.white.opacity(0.1), lineWidth: 0.5)
                    )
                    .environment(\.colorScheme, .dark)
                    .shadow(color: .black.opacity(0.15), radius: 4, y: 1)
            }
            .sharpOffset(x: nameShift, y: 54)
            .allowsHitTesting(false)
    }

    @ViewBuilder private var content: some View {
        if isRow, let columns, let details {
            HStack(spacing: 0) {
                HStack(spacing: 6) {
                    iconView(side: 16)
                    name(size: 12, weight: .regular, lines: 1)
                }
                .frame(width: max(columns.name - lead - 4, 0), alignment: .leading)
                detail(TrayListText.size(details)).frame(width: columns.size, alignment: .trailing)
                detail(details.kind).frame(width: columns.kind, alignment: .leading)
                detail(TrayListText.date(details)).frame(maxWidth: .infinity, alignment: .leading)
            }
        } else if isRow {
            HStack(spacing: 8) {
                iconView(side: 20)
                name(size: 12, weight: .regular, lines: 1)
                Spacer(minLength: 0)
            }
        } else {
            VStack(spacing: 4) {
                // The icon grows and lifts a little under the mouse, without a frame (spec FT-18).
                iconView(side: 44)
                    .scaleEffect(isHovering ? 1.16 : 1)
                    .offset(y: isHovering ? -2 : 0)
                    .shadow(color: .black.opacity(isHovering ? 0.35 : 0), radius: 6, y: 3)
                // The middle is cut, so the end of the name (a shot's time, the extension) stays (spec FT-11c).
                name(size: 11, weight: .medium, lines: 2)
                    .multilineTextAlignment(.center)
                    .frame(width: 90)
            }
        }
    }
}

/// File icons asked from the Finder once per file, not on every redraw (spec FT-16).
@MainActor
enum TrayIcons {
    private static var cache: [String: NSImage] = [:]

    static func icon(for url: URL) -> NSImage {
        if let known = cache[url.path] { return known }
        if cache.count > 500 { cache.removeAll() }
        let icon = NSWorkspace.shared.icon(forFile: url.path)
        cache[url.path] = icon
        return icon
    }
}
