import AppKit
import SwiftUI

/// The large Tray list's column widths: Name, Size and Kind as set, Date Added the rest (spec FT-50, FT-51).
struct TrayColumns: Equatable {
    var name: CGFloat
    var size: CGFloat
    var kind: CGFloat

    /// Room for the disclosure arrow before each row's icon (spec FT-53).
    static let arrow: CGFloat = 14
    /// One level deeper inside an opened folder.
    static let indent: CGFloat = 16
    private static let minDate: CGFloat = 90

    init(widths: [String: CGFloat], in width: CGFloat) {
        size = min(max(widths["size"] ?? 70, 40), 300).whole
        kind = min(max(widths["kind"] ?? 120, 40), 300).whole
        let room = width - size - kind - Self.minDate
        name = min(max(widths["name"] ?? (room - 50), 120), max(room, 120)).whole
    }
}

/// The column titles: a click sorts, the right edge drags the width (spec FT-51, FT-52).
struct TrayListHeader: View {
    @Bindable var browser: TrayBrowser
    let columns: TrayColumns
    @State private var dragStart: CGFloat?

    var body: some View {
        HStack(spacing: 0) {
            title("Name", .name, width: columns.name, key: "name")
            title("Size", .size, width: columns.size, key: "size", trailing: true)
            title("Kind", .kind, width: columns.kind, key: "kind")
            title("Date Added", .added, width: nil, key: nil)
        }
        .frame(height: 20)
        .overlay(alignment: .bottom) { Rectangle().fill(Color.white.level(0.12)).frame(height: 1) }
    }

    private func title(_ text: String, _ column: TrayBrowserSort, width: CGFloat?, key: String?, trailing: Bool = false) -> some View {
        let sort = browser.columnSort?.column == column ? browser.columnSort : nil
        return Button {
            browser.columnSort = TrayColumnSort.clicked(column, from: browser.columnSort)
        } label: {
            HStack(spacing: 3) {
                if trailing { Spacer(minLength: 0) }
                Text(text).lineLimit(1)
                if let sort { Image(systemName: sort.ascending ? "chevron.up" : "chevron.down").font(.notch(size: 8, weight: .bold)) }
                if !trailing { Spacer(minLength: 0) }
            }
            .font(.notch(size: 11, weight: .semibold))
            .foregroundStyle(Color.white.level(sort == nil ? 0.5 : 0.85))
            .padding(.horizontal, 6)
            .frame(maxHeight: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .frame(width: width)
        .frame(maxWidth: width == nil ? .infinity : nil)
        .overlay(alignment: .trailing) { if let key, let width { handle(key, width: width) } }
    }

    /// The column's right edge, dragged sideways.
    private func handle(_ key: String, width: CGFloat) -> some View {
        Rectangle()
            .fill(Color.white.level(0.15))
            .frame(width: 1, height: 12)
            // An invisible zone either side of the line, as in the Finder; the panel's cursor owner asks it (spec FT-51, D-37).
            .frame(width: 10)
            .frame(maxHeight: .infinity)
            .background(ResizeCursorZone())
            .contentShape(Rectangle())
            .offset(x: 5)
            .gesture(
                // Measured on the window, not on the handle that moves with the width, so the columns follow smoothly (spec FT-51).
                DragGesture(minimumDistance: 1, coordinateSpace: .global)
                    .onChanged { drag in
                        PanelCursor.held = .resizeLeftRight
                        let start = dragStart ?? width
                        dragStart = start
                        browser.columnWidths[key] = (start + drag.translation.width).whole
                    }
                    .onEnded { _ in
                        dragStart = nil
                        PanelCursor.held = nil
                    }
            )
    }
}

/// Where the column-resize cursor shows (spec FT-51, J-25).
struct ResizeCursorZone: NSViewRepresentable {
    final class Zone: NSView, PanelCursorProviding {
        func panelCursor(at point: NSPoint) -> NSCursor? { .resizeLeftRight }
        override func hitTest(_ point: NSPoint) -> NSView? { nil }

        /// Told of the pointer itself, also while the panel does not have the keys (spec J-25).
        override func updateTrackingAreas() {
            super.updateTrackingAreas()
            trackingAreas.forEach(removeTrackingArea)
            let options: NSTrackingArea.Options = [.mouseEnteredAndExited, .mouseMoved, .cursorUpdate, .activeAlways, .inVisibleRect]
            addTrackingArea(NSTrackingArea(rect: .zero, options: options, owner: self))
        }

        override func cursorUpdate(with event: NSEvent) { _ = leavesCursorToPanel() }
        override func mouseEntered(with event: NSEvent) { _ = leavesCursorToPanel() }
        override func mouseMoved(with event: NSEvent) { _ = leavesCursorToPanel() }
        override func mouseExited(with event: NSEvent) { _ = leavesCursorToPanel() }
    }

    func makeNSView(context: Context) -> Zone { Zone() }
    func updateNSView(_ nsView: Zone, context: Context) {}
}

/// A row's Size, Kind and Date Added (spec FT-50).
@MainActor
enum TrayListText {
    private static let added: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .short
        formatter.doesRelativeDateFormatting = true
        return formatter
    }()

    static func size(_ entry: TrayBrowserEntry) -> String {
        entry.isFolder ? "--" : ByteCountFormatter.string(fromByteCount: Int64(entry.size), countStyle: .file)
    }

    static func date(_ entry: TrayBrowserEntry) -> String {
        entry.added == .distantPast ? "--" : added.string(from: entry.added)
    }
}
