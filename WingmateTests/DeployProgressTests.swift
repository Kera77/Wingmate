import Foundation
import Testing
@testable import Wingmate

/// A deploy's steps at its Claude Code session (spec CS-16…CS-22).
@MainActor
struct DeployProgressTests {
    private func events(_ lines: [String]) -> String { lines.joined(separator: "\n") }

    private let start = #"{"cmd":"start","t":1000,"version":"1.20.1","kind":"test","folder":"/x/Wingmate","repo":"o/Wingmate","sha":"a"}"#

    @Test func stepsAreReadInOrder() throws {
        let text = events([
            start,
            #"{"cmd":"step","t":1010,"n":1,"name":"Checks","sha":"a"}"#,
            #"{"cmd":"step","t":1070,"n":2,"name":"Version bump","sha":"b"}"#,
            "not json"
        ])
        let deploy = try #require(DeployProgress.parse(text, project: "Wingmate"))
        #expect(deploy.version == "1.20.1")
        #expect(!deploy.isPublic)
        #expect(deploy.step == 2)
        #expect(deploy.sha == "b")
        #expect(deploy.repo == "o/Wingmate")
        let now = Date(timeIntervalSince1970: 1130)
        #expect(deploy.phase(now: now) == .deploying)
        #expect(deploy.summary(now: now) == "Deploy 1.20.1 (test) · 2/7 Version bump · 1 min")
        let lines = deploy.lines(now: now)
        #expect(lines.map(\.state) == [.done, .running, .waiting, .waiting, .waiting, .waiting, .waiting])
        #expect(lines[0].text == "Checks · 1 min")
    }

    @Test func withoutStartThereIsNoDeploy() {
        #expect(DeployProgress.parse(#"{"cmd":"step","t":1,"n":1,"name":"Checks"}"#, project: "W") == nil)
    }

    @Test func failDoneAndStalled() throws {
        let failed = try #require(DeployProgress.parse(events([
            start, #"{"cmd":"step","t":1010,"n":3,"name":"Preflight"}"#, #"{"cmd":"fail","t":1020,"error":"tests failed"}"#
        ]), project: "W"))
        #expect(failed.phase(now: Date(timeIntervalSince1970: 1030)) == .failed)
        #expect(failed.lines(now: Date(timeIntervalSince1970: 1030))[2].state == .failed)

        let done = try #require(DeployProgress.parse(events([start, #"{"cmd":"done","t":1300}"#]), project: "W"))
        #expect(done.phase(now: Date(timeIntervalSince1970: 1400)) == .deployed)
        #expect(done.isShown(now: Date(timeIntervalSince1970: 1400)))
        #expect(!done.isShown(now: Date(timeIntervalSince1970: 1300 + 11 * 60)))

        let quiet = try #require(DeployProgress.parse(events([start, #"{"cmd":"step","t":1000,"n":3,"name":"Preflight"}"#]), project: "W"))
        #expect(quiet.phase(now: Date(timeIntervalSince1970: 1000 + 31 * 60)) == .stalled)
    }

    @Test func theNewVersionRunningFinishesTheInstall() throws {
        let deploy = try #require(DeployProgress.parse(events([start, #"{"cmd":"step","t":1010,"n":6,"name":"Install"}"#]), project: "W"))
        #expect(deploy.installed(runningVersion: "1.20.0").step == 6)
        #expect(deploy.installed(runningVersion: "1.20.1").step == 7)
    }

    @Test func ciRunsOfMainAndTheTag() throws {
        let json = """
        {"workflow_runs":[
          {"head_branch":"v1.20.1","status":"in_progress","conclusion":null,"run_started_at":"2026-12-02T10:00:00Z"},
          {"head_branch":"main","status":"completed","conclusion":"failure"},
          {"head_branch":"preflight","status":"completed","conclusion":"success"}
        ]}
        """
        let runs = DeployCIRun.parse(Data(json.utf8), tag: "v1.20.1")
        #expect(runs.map(\.label) == ["CI", "Release"])
        #expect(runs[0].failed)
        var deploy = try #require(DeployProgress.parse(events([start, #"{"cmd":"step","t":1010,"n":5,"name":"CI"}"#]), project: "W"))
        deploy.runs = runs
        #expect(deploy.phase(now: Date(timeIntervalSince1970: 5000)) == .failed)
        #expect(deploy.lines(now: Date(timeIntervalSince1970: 5000)).filter(\.isRun).count == 2)
    }

    @Test func aDeployGoesToItsWorkingSessionOrItsOwnRow() throws {
        let deploy = try #require(DeployProgress.parse(start, project: "Wingmate"))
        let date = Date()
        let ready = ClaudeSession(id: "a", project: "Wingmate", state: .ready, since: date, lastEvent: date)
        let working = ClaudeSession(id: "b", project: "Wingmate", state: .working, since: date, lastEvent: date)
        let rows = ClaudeSessionService.attach([deploy], to: [ready, working])
        #expect(rows.first { $0.id == "b" }?.deploy != nil)
        #expect(rows.first { $0.id == "a" }?.deploy == nil)
        let alone = ClaudeSessionService.attach([deploy], to: [])
        #expect(alone.map(\.id) == ["deploy:Wingmate"])
        #expect(ClaudeSessionsWing.left(alone, now: Date(timeIntervalSince1970: 1001)) == "Wingmate · Deploying 0/7")
    }
}
