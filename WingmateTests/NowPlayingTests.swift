import Foundation
import Testing
@testable import Wingmate

/// Any player and lyrics (spec MU-11, MU-14).
struct NowPlayingTests {
    @Test func bridgeLineRunsOnWhilePlaying() throws {
        let now = Date()
        let line = #"{"Title":"Song","Artist":"Band","Album":"LP","Duration":200,"ElapsedTime":10,"#
            + #""Timestamp":\#(now.timeIntervalSince1970 - 5),"PlaybackRate":1,"pid":0,"playing":true}"#
        let reading = try #require(NowPlayingBridge.parse(Data(line.utf8), now: now))
        #expect(reading.title == "Song")
        #expect(abs(reading.elapsed - 15) < 0.01)
        #expect(reading.isPlaying)
        #expect(reading.appID == nil)
    }

    @Test func lrcLines() {
        let lines = Lyrics.parseLRC("[00:01.50] One\n[ar:Band]\n[01:02.00]Two")
        #expect(lines.map(\.text) == ["One", "Two"])
        #expect(lines.map(\.time) == [1.5, 62])
        let lyrics = Lyrics(lines: lines)
        #expect(lyrics.isSynced)
        #expect(lyrics.currentIndex(at: 30) == 0)
        #expect(lyrics.currentIndex(at: 0.5) == nil)
    }
}
