import SwiftUI

/// The bar under the tray's files while a file is converted or after it was renamed (spec FT-24…FT-27).
struct TrayFileActionsBar: View {
    let actions: TrayFileActions

    var body: some View {
        HStack(spacing: 8) {
            content
            Spacer(minLength: 0)
        }
        .font(.notch(size: 11))
        .foregroundStyle(.white)
        .padding(.horizontal, 10)
        .frame(height: 30)
        .background(Capsule().fill(Color.white.level(0.1)))
        .transition(.opacity)
    }

    @ViewBuilder
    private var content: some View {
        switch actions.state {
        case let .converting(_, target):
            ProgressView().controlSize(.small)
            Text("Converting to \(target.title)…")
            Button {
                actions.cancel()
            } label: {
                Image(systemName: "xmark").font(.notch(size: 10, weight: .bold))
            }
            .buttonStyle(.notch)
            .help("Stop converting")
        case let .renamed(_, renamed):
            Text("Renamed to \(renamed.lastPathComponent)").lineLimit(1).truncationMode(.middle)
            Button("Undo") { actions.undoRename() }.buttonStyle(.notch)
        case let .message(text):
            Text(text).lineLimit(1)
        case .idle, .renaming:
            EmptyView()
        }
    }
}
