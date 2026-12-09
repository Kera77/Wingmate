import Foundation

/// Takes the tracking parameters out of a link (spec CB-11…CB-16), on the Mac only.
enum LinkCleaner {
    /// What cleaning a link did.
    struct Result: Equatable, Sendable {
        let url: String
        let removed: [String]
    }

    /// The user's changes to the built-in rules, kept as a difference so later built-in names
    /// still apply (spec CB-15). Keys are a site, or `allSites`.
    struct Rules: Equatable, Sendable {
        var added: [String: Set<String>] = [:]
        var disabled: [String: Set<String>] = [:]
        /// Sites whose rules are switched off as a whole.
        var disabledSites: Set<String> = []

        static let none = Rules()
    }

    static let allSites = ""
    /// The one row that stands for every `utm_` name.
    static let utmWildcard = "utm_*"

    static let tracked: Set<String> = [
        "fbclid", "gclid", "dclid", "gbraid", "wbraid", "msclkid", "yclid", "mc_cid", "mc_eid", "igshid", "twclid",
        "ttclid", "li_fat_id", "mkt_tok", "_hsenc", "_hsmi", "__twitter_impression", "fb_action_ids",
        "fb_action_types", "fb_source", "mibextid"
    ]

    /// Names only one site uses as trackers: `t` is the position on YouTube but a tracker on X (spec CB-12).
    static let siteTracked: [String: Set<String>] = [
        "youtube.com": ["si", "pp", "feature", "kw"],
        "youtu.be": ["si", "pp", "feature", "kw"],
        "twitter.com": ["s", "t", "cn", "src", "refsrc", "ref_src", "ref_url"],
        "x.com": ["s", "t", "cn", "src", "refsrc", "ref_src", "ref_url"],
        "instagram.com": ["igsh"],
        "spotify.com": ["si"],
        "reddit.com": [
            "correlation_id", "ref_campaign", "ref_source", "rdt", "share_id", "_branch_match_id", "$deep_link", "$3p",
            "$original_url"
        ],
        "tiktok.com": ["u_code", "preview_pb", "_d", "_t", "_r", "timestamp", "user_id", "share_app_name", "share_iid"]
    ]

    /// The cleaned link, or nil when the text is not one http(s) link. `removed` is empty when nothing went.
    static func clean(_ text: String, rules: Rules = .none) -> Result? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !trimmed.contains(where: \.isWhitespace),
              let components = URLComponents(string: trimmed),
              let scheme = components.scheme?.lowercased(), scheme == "http" || scheme == "https",
              let host = components.host?.lowercased(), !host.isEmpty
        else { return nil }
        // The original text is sliced, so the kept parameters and the fragment stay letter for letter.
        let fragmentStart = trimmed.firstIndex(of: "#") ?? trimmed.endIndex
        guard let queryStart = trimmed[..<fragmentStart].firstIndex(of: "?") else {
            return Result(url: trimmed, removed: [])
        }
        let query = trimmed[trimmed.index(after: queryStart)..<fragmentStart]
        let names = trackedNames(for: host, rules: rules)
        var removed: [String] = []
        let kept = query.split(separator: "&", omittingEmptySubsequences: false).filter { pair in
            let name = decodedName(pair)
            let matches = names.contains(name) || (names.contains(utmWildcard) && name.hasPrefix("utm_"))
            if matches, !removed.contains(name) { removed.append(name) }
            return !matches
        }
        guard !removed.isEmpty else { return Result(url: trimmed, removed: []) }
        let url = String(trimmed[..<queryStart]) + (kept.isEmpty ? "" : "?" + kept.joined(separator: "&"))
            + String(trimmed[fragmentStart...])
        return Result(url: url, removed: removed)
    }

    /// Every name cleaned on this host: the global ones and those of each matching site.
    static func trackedNames(for host: String, rules: Rules) -> Set<String> {
        var names = active(site: allSites, builtIn: tracked.union([utmWildcard]), rules: rules)
        let sites = Set(siteTracked.keys).union(rules.added.keys).subtracting([allSites])
        for site in sites where host == site || host.hasSuffix("." + site) {
            names.formUnion(active(site: site, builtIn: siteTracked[site] ?? [], rules: rules))
        }
        return names
    }

    private static func active(site: String, builtIn: Set<String>, rules: Rules) -> Set<String> {
        guard !rules.disabledSites.contains(site) else { return [] }
        return builtIn.union(rules.added[site] ?? []).subtracting(rules.disabled[site] ?? [])
    }

    /// The name half of a `name=value` pair, percent-decoded (`%75tm_source` is `utm_source`).
    private static func decodedName(_ pair: Substring) -> String {
        let raw = pair.split(separator: "=", maxSplits: 1, omittingEmptySubsequences: false).first.map(String.init) ?? ""
        return (raw.removingPercentEncoding ?? raw).lowercased()
    }

    /// A copy is rewritten only when it is a link alone: not next to an image or a file, and not
    /// a password manager's (spec CB-13).
    static func canRewrite(types: [String]) -> Bool {
        guard !ClipboardRules.isSkipped(types: types) else { return false }
        let ownContent = [
            "public.tiff", "public.png", "public.jpeg", "public.heic", "public.image", "NSTIFFPboardType",
            "public.file-url", "NSFilenamesPboardType", "promise", "com.adobe.pdf", "Apple PDF", "public.movie"
        ]
        return !types.contains { type in ownContent.contains { type.contains($0) } }
    }

    /// A site key from what is typed: a host, a `www.` host or a whole link (spec CB-15).
    static func siteKey(from text: String) -> String? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let host = URLComponents(string: trimmed.contains("://") ? trimmed : "https://" + trimmed)?.host ?? ""
        let key = host.hasPrefix("www.") ? String(host.dropFirst(4)) : host
        return key.contains(".") && !key.contains(where: \.isWhitespace) ? key : nil
    }

    /// One parameter name as typed, without `=`, `&` or spaces.
    static func parameterName(from text: String) -> String? {
        let name = text.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return name.isEmpty || name.contains(where: { $0.isWhitespace || "=&?#".contains($0) }) ? nil : name
    }

    // MARK: - Stored as "site|name" tokens

    static func tokens(_ stored: String?) -> [String: Set<String>] {
        var map: [String: Set<String>] = [:]
        for token in (stored ?? "").split(separator: ",") {
            let parts = token.split(separator: "|", maxSplits: 1, omittingEmptySubsequences: false)
            guard parts.count == 2, !parts[1].isEmpty else { continue }
            map[String(parts[0]), default: []].insert(String(parts[1]))
        }
        return map
    }

    static func stored(_ map: [String: Set<String>]) -> String {
        map.flatMap { site, names in names.map { "\(site)|\($0)" } }.sorted().joined(separator: ",")
    }
}
