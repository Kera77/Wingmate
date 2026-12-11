import Foundation
import Testing
@testable import Wingmate

/// Settings › Automations rules (spec AU-2, AU-4, AU-5).
struct AutomationRuleTests {
    @Test func matchesOnlyItsCompleteSwitchedOnTrigger() {
        var rule = AutomationRule(when: .appOpens, app: "com.example.a", action: .shortcut, target: "Morning")
        #expect(rule.matches(.appOpens, app: "com.example.a"))
        #expect(!rule.matches(.appOpens, app: "com.example.b"))
        #expect(!rule.matches(.appQuits, app: "com.example.a"))
        rule.target = ""
        #expect(!rule.matches(.appOpens, app: "com.example.a"))
        rule = AutomationRule(isOn: false, when: .chargerOn, action: .focusOff)
        #expect(!rule.matches(.chargerOn))
        rule.isOn = true
        #expect(rule.matches(.chargerOn))
    }

    @Test func aMomentFiresOnceAndNotTooLate() {
        let moment = Date(timeIntervalSince1970: 1_000_000)
        #expect(AutomationClock.crossed(moment, after: moment - 20, upTo: moment + 1))
        #expect(!AutomationClock.crossed(moment, after: moment, upTo: moment + 20))
        #expect(!AutomationClock.crossed(moment, after: moment - 3600, upTo: moment + 6 * 60))
    }

    @Test func savedRulesComeBack() throws {
        let rules = [AutomationRule(when: .time, minutes: 510, action: .module, target: "notes")]
        let data = try JSONEncoder().encode(rules)
        #expect(try JSONDecoder().decode([AutomationRule].self, from: data) == rules)
    }
}
