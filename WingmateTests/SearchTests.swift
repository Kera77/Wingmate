import Foundation
import Testing
@testable import Wingmate

/// The search's matching and its file query (spec SF-3, SF-4).
struct SearchTests {
    @Test func everyWordMustMatchWithoutAccents() {
        let query = SearchQuery("  nápl  heti ")
        #expect(query.rank("Heti naplo") == 1)
        #expect(query.rank("Heti terv") == nil)
        #expect(SearchQuery(" ").isEmpty && SearchQuery("").rank("a") == nil)
    }

    @Test func aBetterFitComesFirst() {
        let query = SearchQuery("cal")
        #expect(query.best(["Local", "My Calendar", "Calculator"], text: { $0 }) == ["Calculator", "My Calendar", "Local"])
        #expect(SearchQuery("glass").rank("Appearance", extra: "design glass pill") == 3)
        #expect(query.best(Array(repeating: "cal", count: 20), text: { $0 }).count == SearchQuery.limit)
    }

    @Test func theFileQueryEscapesWhatWasTyped() {
        let predicate = SearchFiles.predicate(["a\"*b"])
        #expect(predicate.hasPrefix("kMDItemFSName == \"*a\\\"\\*b*\"cd && "))
    }

    @Test func onlyTheOwnersFilesShow() {
        #expect(SearchFiles.isShown("/Users/a/Documents/x.pdf", home: "/Users/a"))
        #expect(!SearchFiles.isShown("/Users/a/Library/x.pdf", home: "/Users/a"))
        #expect(!SearchFiles.isShown("/Users/a/.ssh/config", home: "/Users/a"))
        #expect(!SearchFiles.isShown("/Users/ab/x.pdf", home: "/Users/a"))
    }
}
