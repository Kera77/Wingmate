import Foundation
import Testing
@testable import Wingmate

/// Spencer's layouts, the display setups and the countdown (spec SL-1…SL-6), two notices (spec E-30).
struct SpencerTests {
    @Test func layoutsComeFromTheListOutput() {
        let output = "Available layouts:\n  Mac+Monitor+iPad\n  Vibecode\n\n  2 Monitors\n"
        #expect(SpencerService.layouts(from: output) == ["Mac+Monitor+iPad", "Vibecode", "2 Monitors"])
        #expect(SpencerService.layouts(from: "Usage: spencer --list").isEmpty)
    }

    @Test func aDisplaySetupIsTheSameWhateverTheOrder() {
        let builtin = DisplayInfo(vendor: 1552, model: 41_138, serial: 0, name: "Built-in Retina Display", isBuiltin: true)
        let dell = DisplayInfo(vendor: 4268, model: 41_234, serial: 12_345, name: "DELL U2720Q", isBuiltin: false)
        let ipad = DisplayInfo(vendor: 1552, model: 1, serial: 0, name: "Peter's iPad", isBuiltin: false)
        let one = DisplaySetup.make([ipad, builtin, dell])
        let other = DisplaySetup.make([dell, ipad, builtin])
        #expect(one.key == other.key)
        #expect(one.title == "Built-in + DELL U2720Q + Peter's iPad")
        #expect(one.count == 3)
        #expect(DisplaySetup.make([builtin, dell]).key != one.key)
        // A monitor without a serial is told apart by its name.
        let noSerial = DisplayInfo(vendor: 4268, model: 41_234, serial: 0, name: "LG", isBuiltin: false)
        #expect(DisplaySetup.part(of: noSerial) == "4268-41234-LG")
        #expect(DisplaySetup.part(of: ipad) == "sidecar:Peter's iPad")
    }

    @Test func theCancelRimRunsOutInTenSeconds() {
        let start = Date(timeIntervalSince1970: 1000)
        let interval = DateInterval(start: start, duration: 10)
        #expect(CountdownCancelPill.remaining(of: interval, at: start) == 1)
        #expect(abs(CountdownCancelPill.remaining(of: interval, at: start.addingTimeInterval(2.5)) - 0.75) < 0.0001)
        #expect(CountdownCancelPill.remaining(of: interval, at: start.addingTimeInterval(12)) == 0)
    }

    @MainActor @Test func assignmentsAndTheSwitchAreKept() throws {
        let defaults = try #require(UserDefaults(suiteName: "SpencerTests-\(UUID().uuidString)"))
        let service = SpencerService(defaults: defaults)
        #expect(service.autoSwitch)
        service.autoSwitch = false
        defaults.set(["a+b": "2 Monitors"], forKey: SpencerService.assignmentsKey)
        let again = SpencerService(defaults: defaults)
        #expect(!again.autoSwitch)
        #expect(again.assignments["a+b"] == "2 Monitors")
    }

    @Test func aNewNoticeStandsOverTheEarlierOne() {
        let date = Date()
        let whatsNew = StickyNotice(title: "Wingmate updated", detail: "", date: date, symbol: "sparkles", whatsNew: [])
        let claude = StickyNotice(title: "Claude finished", detail: "app", date: date)
        let claudeAgain = StickyNotice(title: "Claude finished", detail: "other", date: date)
        let spencer = StickyNotice(title: "Switching to X", detail: "", date: date, symbol: "rectangle.3.group", sourceName: "Spencer")

        let first = NoticeService.stacked(top: whatsNew, second: nil, new: claude)
        #expect(first.top == claude && first.second == whatsNew)
        // The same source replaces its own notice.
        let second = NoticeService.stacked(top: claude, second: whatsNew, new: claudeAgain)
        #expect(second.top == claudeAgain && second.second == whatsNew)
        // At most two: What's new never drops out.
        let third = NoticeService.stacked(top: claude, second: whatsNew, new: spencer)
        #expect(third.top == spencer && third.second == whatsNew)
        let fourth = NoticeService.stacked(top: claude, second: nil, new: spencer)
        #expect(fourth.second == claude)
    }

    /// Spec CQ-9: the Claude app's and VS Code's questions both stay; the one with buttons keeps the full row.
    @Test func questionsFromTwoAppsStayTogether() {
        let date = Date()
        let reply = ClaudeReplyRequest(replyPath: "/tmp/x", kind: .permission, choices: ["Allow", "Deny"])
        let vsCode = StickyNotice(
            title: "Claude needs you", detail: "", date: date, isQuestion: true, appIdentifier: "com.microsoft.VSCode", reply: reply
        )
        let app = StickyNotice(
            title: "Claude asks", detail: "", date: date, isQuestion: true, appIdentifier: ClaudeAppQuestion.appIdentifier
        )
        let stack = NoticeService.stacked(top: vsCode, second: nil, new: app)
        #expect(stack.top == vsCode && stack.second == app)
        let plainVSCode = StickyNotice(
            title: "Claude needs you", detail: "", date: date, isQuestion: true, appIdentifier: "com.microsoft.VSCode"
        )
        let reverse = NoticeService.stacked(top: app, second: nil, new: plainVSCode)
        #expect(reverse.top == plainVSCode && reverse.second == app)
        let finished = StickyNotice(title: "Claude finished", detail: "", date: date)
        #expect(NoticeService.stacked(top: app, second: nil, new: finished).second == nil)
    }

    @MainActor @Test func dismissingTheTopNoticeMovesTheOtherUp() {
        let notices = NoticeService()
        let claude = StickyNotice(title: "Claude finished", detail: "", date: Date())
        let spencer = StickyNotice(title: "Switching to X", detail: "", date: Date(), sourceName: "Spencer")
        notices.show(claude)
        notices.show(spencer)
        #expect(notices.second == claude)
        notices.dismiss()
        #expect(notices.notice == claude && notices.second == nil)
        #expect(!notices.isShown(spencer))
    }
}

/// Layouts by their displays, from Spencer's database (spec SL-7…SL-9).
struct SpencerLayoutDisplayTests {
    @Test func layoutsAreGreyedOrMatchedByTheirDisplays() {
        let output = "Mac+iPad\t37d8832a\nMac+iPad\tB545\nMacBook\t37D8832A\n2 Monitors\tAAA\n2 Monitors\tBBB\nbroken line\n"
        let found = SpencerLayoutDisplays.parse(output)
        #expect(found.displays["Mac+iPad"] == ["37D8832A", "B545"])
        #expect(found.active == "Mac+iPad")
        let order = ["2 Monitors", "Mac+iPad", "MacBook"]
        let mac = DisplaySetup(key: "builtin", title: "", count: 1, uuids: ["37D8832A"], builtin: ["37D8832A"])
        let ipad = DisplaySetup(key: "builtin+ipad", title: "", count: 2, uuids: ["37D8832A", "B545"], builtin: ["37D8832A"])
        #expect(found.matching(ipad, assignments: [:], order: order) == "Mac+iPad")
        #expect(found.matching(mac, assignments: [:], order: order) == "MacBook")
        let other = DisplaySetup(key: "x", title: "", count: 2, uuids: ["37D8832A", "CCC"], builtin: ["37D8832A"])
        #expect(found.matching(other, assignments: [:], order: order) == nil)
        #expect(found.isAvailable("MacBook", connected: ["37D8832A", "B545"]))
        // One of its displays is enough (spec SL-12): the built-in alone keeps Mac+iPad.
        #expect(found.isAvailable("Mac+iPad", connected: ["37D8832A"]))
        #expect(found.isAvailable("2 Monitors", connected: ["37D8832A", "AAA"]))
        #expect(!found.isAvailable("2 Monitors", connected: ["37D8832A"]))
        #expect(found.isAvailable("Unknown", connected: []))
    }

    /// Only the layouts made for the displays here (spec SL-13), with the real Spencer data where
    /// MacBook was saved with the iPad connected.
    @Test func onlyTheLayoutsMadeForTheseDisplaysCanBeChosen() {
        let found = SpencerLayoutDisplays(displays: [
            "Mac+Monitor+iPad": ["MON", "IPAD", "MAC"], "2 Monitors": ["A", "B"],
            "Mac+iPad": ["MAC", "IPAD"], "MacBook": ["MAC", "IPAD"]
        ])
        let order = ["Mac+Monitor+iPad", "2 Monitors", "Mac+iPad", "MacBook"]
        let remembered = ["builtin": "MacBook", "builtin+ipad": "Mac+iPad"]
        func setup(_ key: String, _ uuids: Set<String>) -> DisplaySetup {
            DisplaySetup(key: key, title: "", count: uuids.count, uuids: uuids, builtin: uuids.contains("MAC") ? ["MAC"] : [])
        }
        // MacBook was saved with the iPad: without it Spencer would save it for the Mac alone (SL-17).
        #expect(found.available(order, in: setup("builtin", ["MAC"]), assignments: remembered).isEmpty)
        #expect(found.available(order, in: setup("builtin+ipad", ["MAC", "IPAD"]), assignments: remembered) == ["Mac+iPad"])
        #expect(found.matching(setup("builtin+ipad", ["MAC", "IPAD"]), assignments: remembered, order: order) == "Mac+iPad")
        #expect(found.available(order, in: setup("all", ["MAC", "IPAD", "MON"]), assignments: remembered) == ["Mac+Monitor+iPad"])
        // Two monitors, lid closed or open: the built-in may be extra.
        #expect(found.available(order, in: setup("two", ["A", "B"]), assignments: remembered) == ["2 Monitors"])
        #expect(found.available(order, in: setup("two+mac", ["A", "B", "MAC"]), assignments: remembered) == ["2 Monitors"])
        // A display missing: not offered, Spencer would drop it from the layout (SL-17).
        #expect(found.available(order, in: setup("new", ["A", "Z"]), assignments: remembered).isEmpty)
        #expect(!found.canRestore("2 Monitors", connected: ["A"]))
        #expect(found.canRestore("2 Monitors", connected: ["A", "B", "MAC"]))
        // No layout has a display here: none, Spencer would refuse them all (SL-16).
        #expect(found.available(order, in: setup("other", ["Q"]), assignments: remembered).isEmpty)
        // Remembered but Spencer would refuse it (no display here, or gone): not offered (SL-16).
        #expect(!found.canRestore("MacBook", connected: ["A", "B"]))
        #expect(!found.canRestore("Gone", connected: ["MAC"]))
        #expect(SpencerLayoutDisplays().canRestore("Gone", connected: ["MAC"]))
        // The displays' UUIDs not read yet (just after login): every layout (SL-14).
        #expect(found.available(order, in: setup("builtin", []), assignments: remembered) == Set(order))
        // Spencer's database unreadable: every layout (SL-8).
        #expect(SpencerLayoutDisplays().available(order, in: setup("builtin", ["MAC"]), assignments: [:]) == Set(order))
    }

    @Test func aDisplaySetupKeepsTheUUIDs() {
        let builtin = DisplayInfo(vendor: 1, model: 2, serial: 0, name: "Built-in", isBuiltin: true, uuid: "abc")
        #expect(DisplaySetup.make([builtin]).uuids == ["ABC"])
        #expect(DisplaySetup.make([builtin]).isKnown)
        // Spec SL-14: a display without its UUID yet, or no display at all, is not known.
        let early = DisplayInfo(vendor: 1, model: 2, serial: 0, name: "Built-in", isBuiltin: true)
        #expect(!DisplaySetup.make([early]).isKnown)
        #expect(!DisplaySetup.make([]).isKnown)
    }
}
