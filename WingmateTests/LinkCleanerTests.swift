import Testing
@testable import Wingmate

/// The link cleaner (spec CB-11…CB-16).
struct LinkCleanerTests {
    @Test func siteRulesStayOnTheirSite() {
        #expect(LinkCleaner.clean("https://x.com/a/status/1?s=20&t=abc")?.url == "https://x.com/a/status/1")
        #expect(LinkCleaner.clean("https://www.youtube.com/watch?v=1&t=42&si=xy")?.url == "https://www.youtube.com/watch?v=1&t=42")
    }

    @Test func keepsTheRestLetterForLetter() {
        let link = "https://example.com/p?q=a%20b&utm_source=news&id=7#part?x"
        #expect(LinkCleaner.clean(link)?.url == "https://example.com/p?q=a%20b&id=7#part?x")
        #expect(LinkCleaner.clean("https://example.com/?utm_medium=x")?.url == "https://example.com/")
        #expect(LinkCleaner.clean("https://example.com/?%75tm_source=x&fbclid=1")?.removed == ["utm_source", "fbclid"])
    }

    @Test func onlyOneHttpLink() {
        #expect(LinkCleaner.clean("see https://a.com/?utm_source=1") == nil)
        #expect(LinkCleaner.clean("ftp://a.com/?utm_source=1") == nil)
        #expect(LinkCleaner.clean("https://a.com/?id=1")?.removed.isEmpty == true)
    }

    @Test func userRules() {
        var rules = LinkCleaner.Rules()
        rules.disabled[LinkCleaner.allSites] = [LinkCleaner.utmWildcard]
        rules.added["example.com"] = ["ref"]
        #expect(LinkCleaner.clean("https://shop.example.com/?ref=a&utm_source=b", rules: rules)?.url
            == "https://shop.example.com/?utm_source=b")
        rules.disabledSites = ["example.com"]
        #expect(LinkCleaner.clean("https://example.com/?ref=a", rules: rules)?.removed.isEmpty == true)
        #expect(LinkCleaner.tokens(LinkCleaner.stored(rules.added)) == rules.added)
    }

    @Test func leavesSecretsAndImagesAlone() {
        #expect(LinkCleaner.canRewrite(types: ["public.utf8-plain-text", "public.url"]))
        #expect(!LinkCleaner.canRewrite(types: ["public.utf8-plain-text", "org.nspasteboard.ConcealedType"]))
        #expect(!LinkCleaner.canRewrite(types: ["public.utf8-plain-text", "public.tiff"]))
        #expect(LinkCleaner.siteKey(from: "https://www.Reddit.com/r/x") == "reddit.com")
        #expect(LinkCleaner.parameterName(from: "a=b") == nil)
    }
}
