import Foundation
import Testing
@testable import Wingmate

/// Keep Awake's lengths, what is left, the end and the battery (spec KA-2…KA-8).
struct KeepAwakeTests {
    @Test func customLengthsFollowTheTimerRulesFromOneMinuteToADay() {
        #expect(KeepAwakeLength.custom(from: "45m") == .minutes(45))
        #expect(KeepAwakeLength.custom(from: "1h 30m") == .minutes(90))
        #expect(KeepAwakeLength.custom(from: "90") == .minutes(90))
        #expect(KeepAwakeLength.custom(from: "0") == nil)
        #expect(KeepAwakeLength.custom(from: "30s") == nil)
        #expect(KeepAwakeLength.custom(from: "25h") == nil)
        #expect(KeepAwakeLength.custom(from: "soon") == nil)
    }

    @Test func lengthsAreStoredAndNamed() {
        for length in KeepAwakeLength.presets + [.minutes(45), .untilTimerEnds, .untilSessionsEnd, .indefinitely] {
            #expect(KeepAwakeLength(stored: length.stored) == length)
        }
        #expect(KeepAwakeLength.presets.map(\.title) == ["30 min", "1 hour", "2 hours"])
        #expect(KeepAwakeLength.minutes(90).title == "1 h 30 min")
        #expect(KeepAwakeLength.firstDefault == .minutes(60))
    }

    @Test func neverAndSessionsGoOnAfterARestart() {
        #expect(KeepAwakeLength.indefinitely.title == "Never")
        #expect(KeepAwake.resumed("indefinitely") == .indefinitely)
        #expect(KeepAwake.resumed("untilSessions") == .untilSessionsEnd)
        #expect(KeepAwake.resumed(true) == .untilSessionsEnd)
        #expect(KeepAwake.resumed(false) == nil)
        #expect(KeepAwake.resumed("60") == nil)
        #expect(KeepAwake.resumed(nil) == nil)
    }

    /// Spec KA-18: any AI's session in the middle of a task, from the end of its log.
    @Test func everyAIsLogTellsWhetherItWorks() {
        let prompt = #"{"type":"user","message":{"role":"user","content":"Hi"}}"#
        let tool = #"{"type":"assistant","message":{"role":"assistant","stop_reason":"tool_use"}}"#
        let end = #"{"type":"assistant","message":{"role":"assistant","stop_reason":"end_turn"}}"#
        let note = #"{"type":"system","subtype":"stop_hook_summary"}"#
        #expect(AISessionLogs.isAtWork(.claude, log: [end, prompt].joined(separator: "\n")))
        #expect(AISessionLogs.isAtWork(.claude, log: [prompt, tool, note].joined(separator: "\n")))
        #expect(!AISessionLogs.isAtWork(.claude, log: [prompt, tool, end, note].joined(separator: "\n")))
        let started = #"{"type":"event_msg","payload":{"type":"task_started"}}"#
        let complete = #"{"type":"event_msg","payload":{"type":"task_complete"}}"#
        #expect(AISessionLogs.isAtWork(.chatgpt, log: [complete, started].joined(separator: "\n")))
        #expect(!AISessionLogs.isAtWork(.chatgpt, log: [started, complete].joined(separator: "\n")))
        #expect(!AISessionLogs.isAtWork(.chatgpt, log: ""))
    }

    @Test func whatIsLeftIsShort() {
        #expect(KeepAwakeLength.remaining(24 * 60) == "24m")
        #expect(KeepAwakeLength.remaining(10) == "1m")
        #expect(KeepAwakeLength.remaining(84 * 60) == "1:24")
        #expect(KeepAwakeLength.remaining(3600) == "1:00")
    }

    @Test func itEndsByTheClockOrTheBattery() {
        let now = Date()
        #expect(KeepAwake.end(now: now, until: now.addingTimeInterval(-1), battery: nil) == .expired)
        #expect(KeepAwake.end(now: now, until: now.addingTimeInterval(60), battery: nil) == nil)
        #expect(KeepAwake.end(now: now, until: nil, battery: 19) == .battery(19))
        #expect(KeepAwake.batteryStop(enabled: true, limit: 20, onBattery: true, level: 19) == 19)
        #expect(KeepAwake.batteryStop(enabled: true, limit: 20, onBattery: true, level: 20) == nil)
        #expect(KeepAwake.batteryStop(enabled: true, limit: 20, onBattery: false, level: 5) == nil)
        #expect(KeepAwake.batteryStop(enabled: false, limit: 20, onBattery: true, level: 5) == nil)
    }
}
