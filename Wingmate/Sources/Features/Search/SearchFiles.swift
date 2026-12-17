import CoreServices
import Foundation

/// Files and folders of the home folder by name, from Spotlight's index (spec SF-3).
enum SearchFiles {
    /// So many are looked at for the best few.
    private static let looked = 400

    /// Every typed word in the name; what a word means to the query language is escaped.
    static func predicate(_ words: [String]) -> String {
        let names = words.map { word in
            let escaped = word.reduce(into: "") { text, character in
                if "\\\"'*".contains(character) { text.append("\\") }
                text.append(character)
            }
            return "kMDItemFSName == \"*\(escaped)*\"cd"
        }
        return (names + ["kMDItemContentTypeTree != \"com.apple.application-bundle\""]).joined(separator: " && ")
    }

    /// Hidden files, the Library's and packages' insides are no one's documents.
    static func isShown(_ path: String, home: String) -> Bool {
        guard path.hasPrefix(home + "/") else { return false }
        let parts = path.dropFirst(home.count + 1).split(separator: "/")
        return parts.first != "Library" && !parts.contains { $0.hasPrefix(".") || $0 == "node_modules" }
    }

    /// Blocks while Spotlight looks: never on the main thread.
    static func find(_ query: SearchQuery, home: String = NSHomeDirectory()) -> [URL] {
        guard let search = MDQueryCreate(nil, predicate(query.words) as CFString, nil, nil) else { return [] }
        MDQuerySetSearchScope(search, [home] as CFArray, 0)
        MDQuerySetMaxCount(search, looked)
        guard MDQueryExecute(search, CFOptionFlags(kMDQuerySynchronous.rawValue)) else { return [] }
        let found = (0..<MDQueryGetResultCount(search)).compactMap { index -> (path: String, used: Date)? in
            guard let pointer = MDQueryGetResultAtIndex(search, index) else { return nil }
            let item = Unmanaged<MDItem>.fromOpaque(pointer).takeUnretainedValue()
            guard let path = MDItemCopyAttribute(item, kMDItemPath) as? String, isShown(path, home: home) else { return nil }
            let used = MDItemCopyAttribute(item, kMDItemLastUsedDate) ?? MDItemCopyAttribute(item, kMDItemFSContentChangeDate)
            return (path, used as? Date ?? .distantPast)
        }
        // The last used first among equally good names.
        return query.best(found.sorted { $0.used > $1.used }, text: { ($0.path as NSString).lastPathComponent })
            .map { URL(fileURLWithPath: $0.path) }
    }
}
