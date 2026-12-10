import Foundation
import Testing
@testable import Wingmate

/// The page's link next to a copy (spec CB-17…CB-22).
struct PageLinkTests {
    @Test func sitesMatchTheirDomainAndPath() {
        #expect(PageLink.entry(from: "https://www.Example.com/Docs/") == "example.com/docs")
        #expect(PageLink.entry(from: "example.com") == "example.com")
        #expect(PageLink.entry(from: "not a site") == nil)
        let entries = ["example.com", "wiki.org/team"]
        #expect(PageLink.matches("https://example.com/a?b=1", entries: entries))
        #expect(PageLink.matches("https://docs.example.com/x", entries: entries))
        #expect(!PageLink.matches("https://notexample.com/x", entries: entries))
        #expect(PageLink.matches("https://wiki.org/team", entries: entries))
        #expect(PageLink.matches("https://www.wiki.org/team/page", entries: entries))
        #expect(!PageLink.matches("https://wiki.org/teams", entries: entries))
        #expect(!PageLink.matches("https://wiki.org/other", entries: entries))
        #expect(!PageLink.matches("file:///example.com", entries: entries))
    }

    @Test func samePageIgnoresTheFragment() {
        #expect(PageLink.pageKey("https://a.com/p?x=1#top") == PageLink.pageKey("https://a.com/p?x=1#end"))
        #expect(PageLink.pageKey("https://a.com/p") != PageLink.pageKey("https://a.com/q"))
    }

    @Test func onlyTheFirstCopyOnAPageBringsItsLink() {
        var tracker = PageLink.Tracker()
        let copy = ClipItem(kind: .text, text: "quote")
        let sites = ["a.com"]
        #expect(tracker.link(for: "https://a.com/p#x", copied: copy, sites: sites, rules: nil) == "https://a.com/p#x")
        #expect(tracker.link(for: "https://a.com/p#y", copied: copy, sites: sites, rules: nil) == nil)
        #expect(tracker.link(for: "https://b.com/", copied: copy, sites: sites, rules: nil) == nil)
        #expect(tracker.link(for: "https://a.com/p", copied: copy, sites: sites, rules: nil) == "https://a.com/p")
        // The copy is the link itself; a cleaned link drops its trackers (spec CB-20).
        var other = PageLink.Tracker()
        #expect(other.link(for: "https://a.com/q", copied: ClipItem(kind: .text, text: "https://a.com/q"), sites: sites, rules: nil) == nil)
        var clean = PageLink.Tracker()
        let rules = LinkCleaner.Rules.none
        #expect(clean.link(for: "https://a.com/r?utm_source=x", copied: copy, sites: sites, rules: rules) == "https://a.com/r")
    }

    @Test func linkGoesRightUnderTheCopy() {
        let copied = ClipItem(kind: .text, text: "quote")
        let old = ClipItem(kind: .text, text: "https://a.com/p")
        let other = ClipItem(kind: .text, text: "older")
        let history = PageLink.adding("https://a.com/p", after: copied.id, to: [copied, other, old], limit: 25)
        #expect(history.map(\.text) == ["quote", "https://a.com/p", "older"])
        #expect(PageLink.adding("https://a.com/p", after: UUID(), to: [copied], limit: 25).map(\.text) == ["quote"])
    }
}
