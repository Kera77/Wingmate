import Foundation
import Testing
@testable import Wingmate

/// Any player (spec MU-11).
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
}
