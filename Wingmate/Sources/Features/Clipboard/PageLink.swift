import AppKit

/// The page's address put into the clipboard history next to a copy made on a listed site
/// (spec CB-17…CB-22).
enum PageLink {
    /// A site as typed or pasted: "example.com" (the domain and its subdomains) or
    /// "example.com/docs" (that path and below); nil when it is no site.
    static func entry(from text: String) -> String? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !trimmed.isEmpty, let host = LinkCleaner.siteKey(from: trimmed),
              let parts = URLComponents(string: trimmed.contains("://") ? trimmed : "https://" + trimmed)
        else { return nil }
        let path = parts.path.hasSuffix("/") ? String(parts.path.dropLast()) : parts.path
        return host + path
    }

    /// The address is on one of the listed sites.
    static func matches(_ address: String, entries: [String]) -> Bool {
        guard let parts = URLComponents(string: address), ["http", "https"].contains(parts.scheme?.lowercased() ?? ""),
              var host = parts.host?.lowercased() else { return false }
        if host.hasPrefix("www.") { host = String(host.dropFirst(4)) }
        let path = parts.path.lowercased()
        return entries.contains { entry in
            let site = entry.split(separator: "/", maxSplits: 1).first.map(String.init) ?? entry
            let prefix = String(entry.dropFirst(site.count))
            guard host == site || host.hasSuffix("." + site) else { return false }
            return prefix.isEmpty || path == prefix || path.hasPrefix(prefix + "/")
        }
    }

    /// The same page: the address without the part after `#` (spec CB-18).
    static func pageKey(_ address: String) -> String {
        address.split(separator: "#", maxSplits: 1, omittingEmptySubsequences: false).first.map(String.init) ?? address
    }

    /// The history with the page's link right under the copied item (spec CB-18): an older copy
    /// of the same link goes, the copy stays first.
    static func adding(_ link: String, after copied: UUID, to items: [ClipItem], limit: Int) -> [ClipItem] {
        var result = items.filter { !($0.kind == .text && $0.text == link) }
        guard let index = result.firstIndex(where: { $0.id == copied }) else { return items }
        result.insert(ClipItem(kind: .text, text: link), at: index + 1)
        return Array(result.prefix(max(limit, 2)))
    }

    /// Remembers the page of the last browser copy: its link goes in only once (spec CB-18).
    struct Tracker {
        private(set) var lastPage: String?

        /// The link to add for a copy made on `address`; nil when it is not a listed site, the
        /// copy before was on the same page, or the copy is the link itself (spec CB-18, CB-20).
        /// `rules`: the link cleaning rules when links are cleaned (spec CB-13).
        mutating func link(for address: String, copied: ClipItem, sites: [String], rules: LinkCleaner.Rules?) -> String? {
            let page = PageLink.pageKey(address)
            defer { lastPage = page }
            guard page != lastPage, PageLink.matches(address, entries: sites) else { return nil }
            let link = rules.flatMap { LinkCleaner.clean(address, rules: $0)?.url } ?? address
            let text = copied.text.trimmingCharacters(in: .whitespacesAndNewlines)
            return copied.kind == .image || (text != link && text != address) ? link : nil
        }
    }

    private static let queue = DispatchQueue(label: "wingmate.page-link")

    /// The front tab's address in a browser AppleScript can read (Ardia, Chrome, Arc, Safari…);
    /// nil for others or when it refuses (spec CB-20).
    static func frontTabAddress(bundleID: String) async -> String? {
        guard let titleKey = BrowserTabBadges.scriptable[bundleID.lowercased()] else { return nil }
        // Safari names its tab "current tab", the Chromium browsers "active tab".
        let tab = titleKey == "name" ? "current tab" : "active tab"
        let source = "tell application id \(AppleScriptRunner.quotedString(bundleID)) to get URL of \(tab) of front window"
        return await AppleScriptRunner.run(source, on: queue, log: "clipboard", what: "page link") { $0.stringValue }
            .flatMap { $0 }
    }
}
