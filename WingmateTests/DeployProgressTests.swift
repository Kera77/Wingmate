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
        #expect(deploy.stepCount == 7)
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
        #expect(failed.isShown(now: Date(timeIntervalSince1970: 1020 + 4 * 60)))
        #expect(!failed.isShown(now: Date(timeIntervalSince1970: 1020 + 6 * 60)))

        let done = try #require(DeployProgress.parse(events([start, #"{"cmd":"done","t":1300}"#]), project: "W"))
        #expect(done.phase(now: Date(timeIntervalSince1970: 1400)) == .deployed)
        #expect(done.isShown(now: Date(timeIntervalSince1970: 1400)))
        #expect(!done.isShown(now: Date(timeIntervalSince1970: 1300 + 11 * 60)))

        let quiet = try #require(DeployProgress.parse(events([start, #"{"cmd":"step","t":1000,"n":3,"name":"Preflight"}"#]), project: "W"))
        #expect(quiet.phase(now: Date(timeIntervalSince1970: 1000 + 31 * 60)) == .stalled)
    }

    @Test func theNewVersionRunningFinishesTheInstall() throws {
        let install = #"{"cmd":"step","t":1010,"n":6,"name":"Install"}"#
        let deploy = try #require(DeployProgress.parse(events([start, install]), project: "Wingmate"))
        #expect(deploy.installed(runningVersion: "1.20.0").step == 6)
        #expect(deploy.installed(runningVersion: "1.20.1").step == 7)
    }

    @Test func ciRunsNewestPerWorkflow() throws {
        let json = """
        {"workflow_runs":[
          {"name":"Release","status":"in_progress","conclusion":null,"run_started_at":"2026-12-02T10:00:00Z"},
          {"name":"CI","status":"completed","conclusion":"failure"},
          {"name":"CI","status":"completed","conclusion":"success"}
        ]}
        """
        let runs = DeployCIRun.parse(Data(json.utf8))
        #expect(runs.map(\.label) == ["Release", "CI"])
        #expect(runs[1].failed)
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

    // MARK: - Any project, its own steps (spec CS-24, CS-25, CL-23)

    @Test func ownStepsAndTheirCIStep() throws {
        let text = events([
            #"{"cmd":"start","t":1000,"title":"Ship web","steps":["Tests","Build","Upload"],"#
                + #""agent":"codex","folder":"/x/web","repo":"o/web","sha":"a"}"#,
            #"{"cmd":"step","t":1010,"n":1,"name":"Tests","ci":false}"#,
            #"{"cmd":"step","t":1020,"name":"Build","ci":true}"#
        ])
        let deploy = try #require(DeployProgress.parse(text, project: "web"))
        #expect(deploy.stepCount == 3)
        #expect(deploy.step == 2)
        #expect(deploy.isInCI)
        #expect(deploy.agent == .chatgpt)
        #expect(deploy.summary(now: Date(timeIntervalSince1970: 1080)) == "Ship web · 2/3 Build · 1 min")
        // Not Wingmate: its running version never finishes the install.
        #expect(deploy.installed(runningVersion: "").step == 2)
    }

    @Test func stepsWithoutAListAreLearnt() throws {
        let text = events([
            #"{"cmd":"start","t":1000,"title":"","steps":[],"agent":""}"#,
            #"{"cmd":"step","t":1010,"name":"Build"}"#,
            #"{"cmd":"step","t":1020,"n":3,"name":"Deploy"}"#
        ])
        let deploy = try #require(DeployProgress.parse(text, project: "x"))
        #expect(deploy.stepNames == ["Build", "Step 2", "Deploy"])
        #expect(deploy.title == "Deploy")
        #expect(deploy.agent == .claude)
    }

    @Test func eachRingShowsItsOwnAIsNewestDeploy() throws {
        let service = ClaudeSessionService()
        let now = Date()
        let start = now.timeIntervalSince1970
        let claude = try #require(DeployProgress.parse(#"{"cmd":"start","t":\#(start),"title":"A","agent":"claude"}"#, project: "a"))
        let gpt = try #require(DeployProgress.parse(#"{"cmd":"start","t":\#(start),"title":"B","agent":"codex"}"#, project: "b"))
        let newer = try #require(DeployProgress.parse(#"{"cmd":"start","t":\#(start + 5),"title":"C","agent":"claude"}"#, project: "c"))
        service.deploys = [claude, gpt, newer]
        #expect(service.ringDeploy(for: .claude, now: now)?.title == "C")
        #expect(service.ringDeploy(for: .chatgpt, now: now)?.title == "B")
        #expect(service.deployingAIs(now: now) == [.claude, .chatgpt])
    }

    /// Spec CL-24: a minute on the ring, ten with its session.
    @Test func aDoneDeployLeavesTheRingAfterAMinute() throws {
        let text = events([#"{"cmd":"start","t":1000,"title":"A"}"#, #"{"cmd":"done","t":1100}"#])
        let done = try #require(DeployProgress.parse(text, project: "a"))
        #expect(done.isOnRing(now: Date(timeIntervalSince1970: 1150)))
        #expect(!done.isOnRing(now: Date(timeIntervalSince1970: 1161)))
        #expect(done.isShown(now: Date(timeIntervalSince1970: 1161)))
    }

    /// Spec CL-24, CL-27, KA-17: at work, two idle minutes, then done; one cut off does not count for ever.
    @Test func aSessionIsBusyUntilTwoMinutesAfterItStopped() throws {
        let service = ClaudeSessionService()
        service.popupEnabled = { false }
        let start = Date(timeIntervalSince1970: 100_000)
        func send(_ name: String, _ date: Date) throws {
            let input: [String: Any] = ["hook_event_name": name, "session_id": "s", "cwd": "/tmp/x"]
            service.handle(try #require(ClaudeSessionEvent(input: input, app: nil, date: date)))
        }
        #expect(service.isBusy(now: start) == nil)
        try send("UserPromptSubmit", start)
        #expect(service.isBusy(now: start.addingTimeInterval(14 * 60)) == true)
        #expect(service.hasUnfinishedWork(now: start.addingTimeInterval(14 * 60)))
        #expect(service.isBusy(now: start.addingTimeInterval(16 * 60)) == false)
        let stop = start.addingTimeInterval(600)
        try send("Stop", stop)
        #expect(!service.hasUnfinishedWork(now: stop))
        #expect(service.isBusy(now: stop.addingTimeInterval(1 * 60)) == true)
        #expect(service.isBusy(now: stop.addingTimeInterval(3 * 60)) == false)
        #expect(!KeepAwake.sessionsEnded(lastWork: stop, now: stop.addingTimeInterval(179)))
        #expect(KeepAwake.sessionsEnded(lastWork: stop, now: stop.addingTimeInterval(180)))
    }

    /// Spec CL-24: a quiet session still counts while its transcript is written.
    @Test func aQuietSessionIsAtWorkWhileItsTranscriptGrows() throws {
        let now = Date()
        let old = now.addingTimeInterval(-16 * 60)
        let file = FileManager.default.temporaryDirectory.appendingPathComponent("transcript-\(UUID().uuidString).jsonl")
        defer { try? FileManager.default.removeItem(at: file) }
        func isAtWork(lastEvent: Date) -> Bool {
            ClaudeSession(id: "a", project: "x", state: .working, since: old, lastEvent: lastEvent, transcript: file.path)
                .isAtWork(now: now)
        }
        #expect(isAtWork(lastEvent: now))
        #expect(!isAtWork(lastEvent: old))
        try Data().write(to: file)
        #expect(isAtWork(lastEvent: old))
        try FileManager.default.setAttributes([.modificationDate: old], ofItemAtPath: file.path)
        #expect(!isAtWork(lastEvent: old))
    }

    @Test func theSkillNamesTheCommand() {
        let text = DeployCommandInstaller.skillText(command: "/x/wingmate-deploy")
        #expect(text.hasPrefix("---\nname: wingmate-deploy"))
        #expect(text.contains(DeployCommandInstaller.marker))
        #expect(text.contains("\"/x/wingmate-deploy\" step <n>"))
    }
}

/// A long-done session is not listed until it works again (spec CL-45).
struct DoneSessionListTests {
    @MainActor @Test func longDoneSessionsGo() {
        let now = Date()
        let old = now.addingTimeInterval(-11 * 60)
        let fresh = now.addingTimeInterval(-60)
        func session(_ state: ClaudeSession.State, _ since: Date) -> ClaudeSession {
            ClaudeSession(id: "a", project: "Wingmate", state: state, since: since, lastEvent: since)
        }
        #expect(!ClaudeSessionService.isListed(session(.ready, old), now: now))
        #expect(!ClaudeSessionService.isListed(session(.finished, old), now: now))
        #expect(ClaudeSessionService.isListed(session(.ready, fresh), now: now))
        #expect(ClaudeSessionService.isListed(session(.working, old), now: now))
        var waiting = session(.ready, old)
        waiting.awaitsDeploy = true
        #expect(ClaudeSessionService.isListed(waiting, now: now))
    }
}
