import SwiftUI

/// The bar under the tray's files while an extension is changed or a file converted (spec FT-24…FT-26).
struct TrayFileActionsBar: View {
    @Bindable var actions: TrayFileActions
    @FocusState private var fieldFocused: Bool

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
        case let .renaming(url):
            Text(url.deletingPathExtension().lastPathComponent + ".").lineLimit(1).truncationMode(.middle)
            TextField("ext", text: $actions.draft)
                .textFieldStyle(.plain)
                .frame(width: 70)
                .focused($fieldFocused)
                .onAppear { fieldFocused = true }
                .onSubmit { actions.submit() }
                .onExitCommand { actions.cancel() }
            Text("Renames the file in its folder.").foregroundStyle(Color.white.level(0.5)).lineLimit(1)
        case let .confirming(url, new):
            Text("Change to .\(new)? The file may not open correctly.").lineLimit(1)
            Button("Change") { actions.rename(url, to: new) }.buttonStyle(.notch)
            Button("Cancel") { actions.cancel() }.buttonStyle(.notch)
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
        case .idle:
            EmptyView()
        }
    }
}
