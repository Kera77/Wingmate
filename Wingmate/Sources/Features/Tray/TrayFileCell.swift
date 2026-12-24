import AppKit
import SwiftUI
import UniformTypeIdentifiers

/// A file: its icon and name; drag it out, double-click opens it.
struct TrayFileCell: View {
    let url: URL
    var isChosen = false
    /// Clicked: the icon stays larger and the tile is wide enough for the whole name (spec FT-58).
    var isEnlarged = false
    var nameWidth: CGFloat = 90
    /// Picked with others, to delete them together (spec FT-59).
    var selection: TraySelection?
    /// One line with a small icon (list), or a tile.
    var isRow = false
    /// The large list's columns and the row's details; the space before the cell (spec FT-50, FT-53).
    var columns: TrayColumns?
    var details: TrayBrowserEntry?
    var lead: CGFloat = 0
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
    private static var pop: Animation { Motion.quick }

    var body: some View {
        content
            .padding(4)
            .background(
                RoundedRectangle(cornerRadius: AppleStyle.corner(8), style: .continuous)
                    // In the grid the hovered file is the chosen one (spec FT-8c): only its icon grows, no grey (spec FT-19).
                    .fill(Color.white.level(isSelected || (isChosen && isRow) ? 0.16 : 0))
            )
            .overlay(alignment: isRow ? .trailing : .topTrailing) {
                if isSelected {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.notch(size: 13))
                        .foregroundStyle(Theme.blue)
                        .padding(4)
                }
            }
            .accessibilityAddTraits(isSelected ? .isSelected : [])
            .contentShape(Rectangle())
            // Dragged out as the file itself, into Finder, a browser or web mail (spec FT-12, FT-20).
            .overlay {
                // The name field takes the clicks while it is edited.
                if !isRenaming {
                    TrayDragSource(url: url, move: move, moved: moved) { clicks, keys in
                        if let selection, !keys.isDisjoint(with: [.command, .shift]) {
                            selection.click(url, range: keys.contains(.shift))
                        } else if clicks >= 2 {
                            if let open { open() } else { NSWorkspace.shared.open(url) }
                        } else {
                            selection?.clear(anchor: url)
                            choose()
                        }
                    }
                }
            }
            // No tooltip and no name card on hover: the name stands under the icon (spec FT-56).
            .onHover { hovering in
                // While a file is dragged nothing it passes over lights up (spec FT-32).
                let hovering = hovering && !isDragging && NSEvent.pressedMouseButtons == 0
                withAnimation(Self.pop) { isHovering = hovering }
                if hovering { hovered() }
            }
            .zIndex(isHovering ? 1 : 0)
    }

    private var isDragging: Bool { TrayDragSides.shared.file != nil }

    private var isSelected: Bool { selection?.urls.contains(url) == true }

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
                    .scaleEffect(isHovering || isEnlarged ? 1.16 : 1)
                    .offset(y: isHovering ? -2 : 0)
                    .shadow(color: .black.opacity(isHovering ? 0.35 : 0), radius: 6, y: 3)
                // The middle is cut, so the end of the name (a shot's time, the extension) stays (spec FT-11c).
                name(size: 11, weight: .medium, lines: 2)
                    .multilineTextAlignment(.center)
                    .frame(width: nameWidth)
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
