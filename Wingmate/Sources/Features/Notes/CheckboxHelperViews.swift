import SwiftUI

/// One thin line over the bottom bar when the note shown needs the helper shortcut (spec J-32).
struct CheckboxHelperStrip: View {
    var store: NotesStore
    var isActive: Bool

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "checklist")
                .foregroundStyle(NotesWorkspaceView.accent)
                .accessibilityHidden(true)
            Text(store.readOnlyReason == nil
                ? "Real checkboxes in Apple Notes need a free shortcut."
                : "Editing this note's lists and checkboxes needs a free shortcut.")
                .foregroundStyle(Color.white.level(0.7))
                .lineLimit(1)
            Spacer(minLength: 0)
            Button("Add Shortcut…", action: NotesCheckboxHelper.offerToAdd)
                .controlSize(.small)
                .help("Opens Shortcuts: press Add Shortcut there, then Always Allow when macOS asks. Needed once.")
        }
        .font(.notch(size: 11))
        .padding(.horizontal, 8)
        .frame(height: 26)
        .background(RoundedRectangle(cornerRadius: AppleStyle.corner(7), style: .continuous).fill(Color.white.level(0.08)))
        .padding(.top, 4)
        .task(id: isActive) { if isActive { await store.waitForCheckboxHelper() } }
    }
}

/// The same shortcut in Settings › Modules › Notes checkboxes (spec J-32).
struct CheckboxHelperSection: View {
    @State private var isInstalled: Bool?

    var body: some View {
        if NotesCheckboxHelper.isSupported {
            Section {
                LabeledContent("\(NotesCheckboxHelper.name) shortcut") {
                    switch isInstalled {
                    case nil: ProgressView().controlSize(.small)
                    case true?: Label("Added", systemImage: "checkmark.circle.fill").foregroundStyle(.green)
                    case false?: Button("Add Shortcut…", action: NotesCheckboxHelper.offerToAdd)
                    }
                }
                .task {
                    while !Task.isCancelled, isInstalled != true {
                        isInstalled = await NotesBridge().hasCheckboxHelper()
                        try? await Task.sleep(for: .seconds(3))
                    }
                }
            } header: {
                Text("Notes checkboxes")
            } footer: {
                Text("Lets you edit and tick the checkboxes and lists of Apple Notes in the notch, and makes the ones you write "
                    + "here real checkboxes in Notes. Press Add Shortcut in the Shortcuts app, then Always Allow when macOS asks.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }
}
