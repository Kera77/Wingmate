import SwiftUI

/// Settings › Menu bar: the spaces among the menu bar icons (spec MB-5).
struct MenuBarSettingsView: View {
    var spacers: MenuBarSpacerService

    var body: some View {
        Form {
            MenuBarTintSection(tint: MenuBarTintService.shared)

            Section {
                if spacers.spacers.isEmpty {
                    Text("No spaces yet.")
                        .foregroundStyle(.secondary)
                }
                ForEach(Array(spacers.spacers.enumerated()), id: \.element.id) { index, spacer in
                    HStack(spacing: 10) {
                        Text(spacer.hidesIcons ? "Hiding space" : "Space \(index + 1)")
                        Spacer()
                        Picker("Style", selection: Binding(get: { spacer.style }, set: { spacers.setStyle($0, of: spacer.id) })) {
                            ForEach(MenuBarSpacer.Style.choices(hiding: spacer.hidesIcons), id: \.self) { Text($0.rawValue).tag($0) }
                        }
                        .labelsHidden()
                        .fixedSize()
                        Picker("Width", selection: Binding(get: { spacer.width }, set: { spacers.setWidth($0, of: spacer.id) })) {
                            ForEach(MenuBarSpacer.Width.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                        }
                        .labelsHidden()
                        .fixedSize()
                        if spacer.hidesIcons {
                            Button(spacer.isOpen ? "Hide Icons" : "Show Icons") { spacers.setOpen(!spacer.isOpen) }
                        } else {
                            // Hidden while no icon stands left of it (spec MB-14).
                            Toggle("Hide when alone", isOn: Binding(
                                get: { spacer.hidesWhenAlone }, set: { spacers.setHidesWhenAlone($0, of: spacer.id) }
                            ))
                            .toggleStyle(.checkbox)
                            .help("Hide this space while no menu bar icon stands left of it")
                        }
                        Button {
                            spacers.remove(spacer.id)
                        } label: {
                            Image(systemName: "minus.circle")
                        }
                        .buttonStyle(.borderless)
                        .help("Remove this space")
                        .accessibilityLabel("Remove space \(index + 1)")
                    }
                }
                if let space = spacers.hidingSpace { hiddenIconsRow(isOpen: space.isOpen) }
                HStack {
                    Button("Add Space") { spacers.add() }
                    Button("Add Hiding Space") { spacers.add(hidingIcons: true) }
                        .disabled(spacers.hidingSpace != nil)
                }
            } header: {
                Text("Menu bar spaces")
            } footer: {
                Text("A new space appears at the left end of the menu bar icons. Hold ⌘ and drag it to where you want it; "
                    + "macOS keeps the place. Click a space for its style, width or to remove it. "
                    + "\"Hide when alone\" hides a space while no menu bar icon stands left of it.\n"
                    + "A hiding space hides every icon left of it: ⌘-drag icons behind it, then click it to hide or show them. "
                    + "Right-click (or ⌥-click) it for its menu.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
    }

    /// What stands behind the hiding space (spec MB-37).
    private func hiddenIconsRow(isOpen: Bool) -> some View {
        LabeledContent(isOpen ? "Behind the hiding space" : "Hidden now") {
            VStack(alignment: .trailing, spacing: 2) {
                Text(spacers.hiddenIcons.isEmpty ? "No icons" : spacers.hiddenIcons.map(\.name).joined(separator: ", "))
                if let note = spacers.hidingNote { Text(note).font(.caption) }
            }
            .multilineTextAlignment(.trailing)
        }
    }
}
