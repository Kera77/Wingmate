import SwiftUI

/// Settings › Clipboard › Copy the page link too (spec CB-19).
struct PageLinkSettingsSection: View {
    @Bindable var clipboard: ClipboardStore
    @State private var draft = ""

    var body: some View {
        Section {
            ForEach(clipboard.pageLinkSites, id: \.self) { site in
                HStack {
                    Text(site)
                    Spacer()
                    Button("Remove") { clipboard.pageLinkSites.removeAll { $0 == site } }
                        .buttonStyle(.link)
                }
            }
            HStack {
                // Framed, with a prompt: a bare Form field looked like a label (spec CB-23).
                TextField("Site or link", text: $draft, prompt: Text("Type a site or paste its link here"))
                    .labelsHidden()
                    .textFieldStyle(.roundedBorder)
                    .onSubmit(add)
                Button("Add Site", action: add)
                    .disabled(PageLink.entry(from: draft) == nil)
            }
        } header: {
            Text("Copy the page link too")
        } footer: {
            Text("When you copy something on these sites in Ardia, Chrome, Arc, Safari or another scriptable browser, "
                + "the page's link goes into the clipboard history right under it, the first time you copy on that page. "
                + "A domain covers its subdomains; with a path, only the pages under it.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    private func add() {
        guard let entry = PageLink.entry(from: draft) else { return }
        if !clipboard.pageLinkSites.contains(entry) { clipboard.pageLinkSites.append(entry) }
        draft = ""
    }
}
