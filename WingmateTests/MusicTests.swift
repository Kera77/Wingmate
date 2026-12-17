import Foundation
import Testing
@testable import Wingmate

/// The music module and its cover beside the notch.
@MainActor
struct MusicTests {
    private let fields = [
        "playing", "Song", "Artist", "Album", "https://i.scdn.co/image/abc", "215000", "61.5", "true", "false", "64",
        "spotify:track:1"
    ]

    @Test func spotifysAnswerIsRead() throws {
        let playing = try #require(NowPlaying.parse(fields))
        #expect(playing.isPlaying)
        #expect(playing.title == "Song")
        #expect(playing.duration == 215)
        #expect(playing.position == 61.5)
        #expect(playing.isShuffling && !playing.isRepeating)
        #expect(playing.volume == 64)
        #expect(playing.artworkURL?.host == "i.scdn.co")
    }

    @Test func stoppedOrBrokenAnswersGiveNothing() {
        #expect(NowPlaying.parse(["stopped"]) == nil)
        var paused = fields
        paused[0] = "paused"
        paused[4] = "http://example.com/x.jpg"
        let parsed = NowPlaying.parse(paused)
        #expect(parsed?.isPlaying == false)
        // Only secure cover addresses are loaded.
        #expect(parsed?.artworkURL == nil)
    }

    @Test func theCoversColourIsItsMostCommonLivelyHue() {
        // 3 red pixels, 1 grey, 1 blue: red wins, made bright enough for the black notch.
        let pixels: [UInt8] = [200, 20, 20, 255, 200, 20, 20, 255, 190, 30, 30, 255, 128, 128, 128, 255, 20, 20, 200, 255]
        let color = ArtworkColor.dominant(rgba: pixels)
        #expect(color.red > 0.7 && color.green < 0.3 && color.blue < 0.3)
        // A grey cover gives the soft white.
        #expect(ArtworkColor.dominant(rgba: [120, 120, 120, 255, 30, 30, 30, 255]) == ArtworkColor.fallback)
    }

    /// The monochrome player's line takes the glass's tint, the plain one the cover's colour (spec MU-23, MU-25).
    @Test func theMonochromeLineFollowsTheTint() throws {
        let defaults = try #require(UserDefaults(suiteName: "MusicTests-\(UUID().uuidString)"))
        #expect(!MusicPlayerSettings(defaults: defaults).isMonochrome)
        MusicPlayerSettings(defaults: defaults).isMonochrome = true
        #expect(MusicPlayerSettings(defaults: defaults).isMonochrome)
        // A dark tint is lightened for the black notch.
        #expect(ArtworkColor.brightened(ArtworkColor.RGB(red: 0.1, green: 0, blue: 0)).red >= 0.74)
    }

    @Test func aPausedCoverHidesAfterTheChosenTime() {
        let now = Date(timeIntervalSince1970: 1000)
        let paused = now.addingTimeInterval(-120)
        #expect(!MusicService.hidesCover(isPlaying: true, pausedSince: nil, after: 0, byHand: true, now: now))
        #expect(MusicService.hidesCover(isPlaying: false, pausedSince: paused, after: 1, byHand: false, now: now))
        #expect(!MusicService.hidesCover(isPlaying: false, pausedSince: paused, after: 5, byHand: false, now: now))
        #expect(!MusicService.hidesCover(isPlaying: false, pausedSince: paused, after: nil, byHand: false, now: now))
        #expect(MusicService.hidesCover(isPlaying: false, pausedSince: paused, after: nil, byHand: true, now: now))
    }

    @Test func aLongTrackNameRunsThroughThenCloses() {
        #expect(MusicMarquee.duration(overflow: 0) == 4)
        // One second before, 80 points at 40 per second, one second after (spec MU-4b).
        #expect(MusicMarquee.duration(overflow: 80) == 4)
        #expect(MusicMarquee.duration(overflow: 200) == 7)
    }

    @Test func theProgressBarMapsClicksToSeconds() {
        #expect(MusicProgressBar.seconds(at: 50, width: 200, duration: 240) == 60)
        #expect(MusicProgressBar.seconds(at: -10, width: 200, duration: 240) == 0)
        #expect(MusicProgressBar.seconds(at: 500, width: 200, duration: 240) == 240)
        #expect(MusicProgressBar.time(125.9) == "2:05")
    }

    @Test @MainActor func theCoverSitsLeftOfTheNotchAndStatsOpenTheirModule() {
        let glance = MusicIndicator.Glance(
            trackID: "1", title: "Song", artist: "A", isPlaying: true, artwork: nil, tint: ArtworkColor.fallback
        )
        let items = IndicatorItem.items(
            meetings: [], usage: nil, tasks: TaskCount(count: 2, isToday: true), music: glance, stats: 2
        )
        // The tasks next to the notch (spec CS-29).
        #expect(items.map(\.id) == ["music", "tasks", "stats"])
        // The cover is at the far left, and drops its player down (spec MU-2, MU-22).
        #expect(items[0].opensModule == nil)
        #expect(items[0].slotWidth == 0)
        #expect(IndicatorItem.iconSlots(for: items).isEmpty)
        let layout = IndicatorLayout(items: items)
        #expect(layout.musicSlot == 0)
        #expect(layout.rightWidth == IndicatorLayout.statsWidth(values: 2) + IndicatorLayout.tasksSlotWidth
            + IndicatorLayout.spacing + 2 * IndicatorLayout.padding)
        #expect(items[2].opensModule == .stats)
        #expect(items[1].opensModule == nil)
    }

    /// The music outside the badges and the icons, hovered there; a round end comes closer (spec MU-22).
    @Test func theMusicStandsAtTheLeftEnd() {
        let notch = CGRect(x: 500, y: 868, width: 200, height: 32)
        var layout = IndicatorLayout(slotWidths: [0, 30], iconSlots: [1], badgeWidths: [26, 34])
        let without = layout.leftWidth
        layout.musicSlot = 0
        #expect(layout.leftWidth == without + IndicatorLayout.ringSlotWidth + IndicatorLayout.badgeSpacing)
        layout.musicGap = 2
        #expect(layout.leftWidth == without + IndicatorLayout.ringSlotWidth + IndicatorLayout.badgeSpacing - 6)
        let music = CGPoint(x: notch.minX - layout.leftWidth + 2 + IndicatorLayout.ringSlotWidth / 2, y: notch.midY)
        #expect(layout.slot(at: music, notchRect: notch) == 0)
        #expect(layout.badge(at: music, notchRect: notch) == nil)
        let badge = layout.badgeRange(0, notchRect: notch)
        #expect(badge.lowerBound == notch.minX - layout.leftWidth + 2 + IndicatorLayout.ringSlotWidth + IndicatorLayout.badgeSpacing)
        let onBadge = CGPoint(x: badge.lowerBound + 13, y: notch.midY)
        #expect(layout.badge(at: onBadge, notchRect: notch) == 0)
        #expect(layout.slot(at: onBadge, notchRect: notch) == nil)
        #expect(layout.slot(at: CGPoint(x: layout.iconCenter(notchRect: notch), y: notch.midY), notchRect: notch) == 1)
    }
}
