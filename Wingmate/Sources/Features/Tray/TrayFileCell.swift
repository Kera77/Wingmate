import AppKit
import SwiftUI
import UniformTypeIdentifiers

/// A file: its icon and name; drag it out, double-click opens it.
struct TrayFileCell: View {
    let url: URL
    var isChosen = false
    /// One line with a small icon (list), or a tile.
    var isRow = false
    /// The grid's width; 0 when unknown.
    var gridWidth: CGFloat = 0
    /// Dragged out, the file moves (a tray file) or is copied (an attached folder's).
    var move = false
    /// Renaming in place under the icon (spec FT-27).
    var actions: TrayFileActions?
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
                if isHovering && !isRow && !isRenaming {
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
                withAnimation(Self.pop) { isHovering = hovering }
                if hovering { hovered() }
            }
            .zIndex(isHovering ? 1 : 0)
    }

    private var isRenaming: Bool { actions?.state == .renaming(url) }

    /// The name, or the field that renames the file: Enter saves, Esc cancels (spec FT-27).
    @ViewBuilder private func name(size: CGFloat, weight: Font.Weight, lines: Int) -> some View {
        if let actions, isRenaming {
            TrayNameField(actions: actions, size: size)
        } else {
            Text(url.lastPathComponent)
                .font(.notch(size: size, weight: weight))
                .foregroundStyle(.white)
                .lineLimit(lines)
                .truncationMode(.middle)
        }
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
        let icon = Image(nsImage: TrayIcons.icon(for: url)).resizable().scaledToFit()
        if isRow {
            HStack(spacing: 8) {
                icon.frame(width: 20, height: 20)
                name(size: 12, weight: .regular, lines: 1)
                Spacer(minLength: 0)
            }
        } else {
            VStack(spacing: 4) {
                // The icon grows and lifts a little under the mouse, without a frame (spec FT-18).
                icon.frame(width: 44, height: 44)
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

/// The file's name being edited in place; it starts with the name selected up to the extension.
private struct TrayNameField: View {
    @Bindable var actions: TrayFileActions
    let size: CGFloat
    @FocusState private var focused: Bool

    var body: some View {
        TextField("Name", text: $actions.draft)
            .textFieldStyle(.plain)
            .font(.notch(size: size, weight: .medium))
            .foregroundStyle(.white)
            .padding(.horizontal, 3)
            .background(RoundedRectangle(cornerRadius: 4).fill(Color.white.level(0.15)))
            .focused($focused)
            .onAppear { focused = true }
            .onSubmit { actions.submit() }
            .onExitCommand { actions.cancel() }
            // Clicking elsewhere keeps the old name.
            .onChange(of: focused) { _, isFocused in if !isFocused, case .renaming = actions.state { actions.cancel() } }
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
