import SwiftUI

/// Settings › Clipboard › Links: automatic cleaning, the rules and a test field (spec CB-13, CB-15).
struct LinkCleanerSettingsSection: View {
    @Bindable var clipboard: ClipboardStore
    @State private var test = ""
    @State private var siteDraft = ""
    @State private var nameDraft = ""

    var body: some View {
        Section {
            Toggle("Clean links when copied", isOn: $clipboard.cleansLinks)
            TextField("Try a link", text: $test)
            if let result = LinkCleaner.clean(test, rules: clipboard.linkRules) {
                Text(result.url)
                    .font(.caption.monospaced())
                    .textSelection(.enabled)
                Text(result.removed.isEmpty ? "Nothing to clean" : "Removed " + result.removed.joined(separator: ", "))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        } header: {
            Text("Links")
        } footer: {
            Text("Takes tracking parameters such as utm_source or fbclid out of a copied link, on this Mac only. "
                + "Copies from password managers and links next to an image or a file are left alone. "
                + "Right-click a link in the clipboard › Clean Link works with this off too.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        Section {
            ForEach(sites, id: \.self) { site in
                DisclosureGroup {
                    ForEach(names(of: site), id: \.self) { name in
                        Toggle(name, isOn: binding(site: site, name: name))
                    }
                } label: {
                    Toggle(site.isEmpty ? "All sites" : site, isOn: siteBinding(site))
                }
            }
            HStack {
                TextField("Site (optional)", text: $siteDraft)
                TextField("Parameter name", text: $nameDraft)
                Button("Add", action: add)
                    .disabled(LinkCleaner.parameterName(from: nameDraft) == nil
                        || !(siteDraft.isEmpty || LinkCleaner.siteKey(from: siteDraft) != nil))
            }
        } header: {
            Text("Link cleaning rules")
        } footer: {
            Text("A name is the part left of the = in a link, such as utm_source. A site's names apply to it and its "
                + "subdomains only, because the same name can be real data elsewhere (t is the playback time on YouTube).")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    private var sites: [String] {
        [LinkCleaner.allSites] + Set(LinkCleaner.siteTracked.keys).union(clipboard.linkRules.added.keys)
            .subtracting([LinkCleaner.allSites]).sorted()
    }

    private func names(of site: String) -> [String] {
        let builtIn = site == LinkCleaner.allSites
            ? LinkCleaner.tracked.union([LinkCleaner.utmWildcard]) : LinkCleaner.siteTracked[site] ?? []
        return builtIn.union(clipboard.linkRules.added[site] ?? []).sorted()
    }

    private func binding(site: String, name: String) -> Binding<Bool> {
        Binding {
            !(clipboard.linkRules.disabled[site] ?? []).contains(name)
        } set: { isOn in
            if isOn { clipboard.linkRules.disabled[site]?.remove(name) } else {
                clipboard.linkRules.disabled[site, default: []].insert(name)
            }
        }
    }

    private func siteBinding(_ site: String) -> Binding<Bool> {
        Binding {
            !clipboard.linkRules.disabledSites.contains(site)
        } set: { isOn in
            if isOn { clipboard.linkRules.disabledSites.remove(site) } else { clipboard.linkRules.disabledSites.insert(site) }
        }
    }

    private func add() {
        guard let name = LinkCleaner.parameterName(from: nameDraft) else { return }
        let site = siteDraft.isEmpty ? LinkCleaner.allSites : LinkCleaner.siteKey(from: siteDraft) ?? LinkCleaner.allSites
        clipboard.linkRules.added[site, default: []].insert(name)
        clipboard.linkRules.disabled[site]?.remove(name)
        nameDraft = ""
        siteDraft = ""
    }
}
