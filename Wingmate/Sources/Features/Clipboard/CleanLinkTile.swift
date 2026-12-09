import SwiftUI

/// The Home's Clean Link tile: cleans the link on the clipboard and says what went (spec CB-14).
struct CleanLinkTile: View {
    let clipboard: ClipboardStore
    @State private var message: String?
    @State private var resetTask: Task<Void, Never>?

    var body: some View {
        Button {
            message = clipboard.cleanClipboardLink()
            resetTask?.cancel()
            resetTask = Task {
                try? await Task.sleep(for: .seconds(2))
                if !Task.isCancelled { message = nil }
            }
        } label: {
            VStack(alignment: .leading, spacing: 3) {
                Image(systemName: "link.badge.plus").font(.system(size: 14, weight: .semibold))
                Spacer(minLength: 0)
                Text(message ?? "Clean the copied link")
                    .font(.notch(size: 10))
                    .foregroundStyle(message == nil ? .secondary : .primary)
                    .lineLimit(3)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help("Takes tracking parameters out of the link on the clipboard")
    }
}
