import Foundation
import Testing
@testable import Wingmate

/// My Day's lists, the session state beside the ring and the solid menu bar (spec MD-3, CS-27, MB-19).
@MainActor
struct MyDayTests {
    private func task(_ id: String, _ due: Date?, time: Bool) -> ReminderItem {
        ReminderItem(id: id, title: id, listID: "l", due: due, dueHasTime: time, priority: 0, isCompleted: false, created: nil)
    }

    @Test func timedTasksFirstThenTheRestDimmed() throws {
        let calendar = Calendar.current
        let now = try #require(calendar.date(bySettingHour: 9, minute: 0, second: 0, of: Date()))
        let today = calendar.startOfDay(for: now)
        let hour = { (hour: Int) in today.addingTimeInterval(TimeInterval(hour) * 3600) }
        let open = [
            task("late", hour(17), time: true), task("early", hour(8), time: true), task("dayOnly", today, time: false),
            task("yesterday", hour(-10), time: true), task("tomorrow", hour(30), time: true), task("undated", nil, time: false)
        ]
        let due = MyDay.tasks(open, now: now)
        #expect(due.timed.map(\.id) == ["early", "late"])
        #expect(due.other.map(\.id) == ["yesterday", "dayOnly"])
    }

    @Test func deployStepStandsBesideTheRing() {
        let now = Date()
        var session = ClaudeSession(id: "a", project: "Wingmate", state: .working, since: now, lastEvent: now)
        #expect(IndicatorLayout.sessionGlanceText(session, now: now) == "Working")
        var deploy = DeployProgress(project: "Wingmate", started: now, updated: now)
        deploy.stepNames = ["Checks", "Version bump", "Preflight", "Push and tag", "CI and release build", "Install", "Verify"]
        deploy.step = 5
        session.deploy = deploy
        #expect(IndicatorLayout.sessionGlanceText(session, now: now) == "5/7 CI and release build")
        let ready = ClaudeSession(id: "b", project: "Other", state: .ready, since: now, lastEvent: now)
        #expect(IndicatorItem.currentSession([ready, session], now: now)?.id == "a")
    }

    @Test func todayTileMovedToMyDay() {
        #expect(HomeTile(saved: "home.today") == .today)
        #expect(HomeTile.today.feature == .myDay)
    }

    @Test func solidOnlyUnderTheTitles() {
        var style = MenuBarTintStyle()
        style.opacity = 1
        #expect(style.shownOpacity(over: true) == MenuBarTintStyle.overMenuBarLimit)
        #expect(style.shownOpacity(over: false) == 1)
    }
}
