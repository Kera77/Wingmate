import SwiftUI

/// The line between the notes' names and the text, dragged to show more of either (spec J-25).
struct NotesDivider: View {
    /// The module's width.
    let width: CGFloat

    static let shareKey = "notesSidebarShare"
    @AppStorage(Self.shareKey) private var share = 0.0
    @State private var dragStart: CGFloat?

    var body: some View {
        Rectangle()
            .fill(Color.white.level(dragStart == nil ? 0.1 : 0.3))
            .frame(width: 1)
            .overlay {
                // An invisible zone either side of the line, as between the Tray's columns (spec FT-51).
                Color.clear
                    .frame(width: 11)
                    .background(ResizeCursorZone())
                    .contentShape(Rectangle())
                    .gesture(drag)
                    .accessibilityLabel("Drag to resize the list")
            }
            .zIndex(1)
    }

    private var drag: some Gesture {
        DragGesture(minimumDistance: 1, coordinateSpace: .global)
            .onChanged { value in
                guard width > 0 else { return }
                PanelCursor.held = .resizeLeftRight
                let start = dragStart ?? NotesWorkspaceView.sidebarWidth(for: width, share: share)
                dragStart = start
                // Kept within what is shown, so the line never lags behind the pointer on the way back.
                let shown = NotesWorkspaceView.sidebarWidth(for: width, share: max((start + value.translation.width) / width, 0.01))
                share = shown / width
            }
            .onEnded { _ in
                dragStart = nil
                PanelCursor.held = nil
            }
    }
}
