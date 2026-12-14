import Foundation
import Testing
@testable import Wingmate

/// Answers from the notch and the Sessions tab (spec CQ-5, CQ-6, CS-1…CS-3).
@MainActor
struct ClaudeSessionTests {
    private func question(options: [String], multiSelect: Bool = false, count: Int = 1) -> [String: Any] {
        let one: [String: Any] = [
            "question": "Which colour?", "header": "Colour", "multiSelect": multiSelect,
            "options": options.map { ["label": $0, "description": ""] }
        ]
        return [
            "hook_event_name": "PreToolUse", "tool_name": "AskUserQuestion", "session_id": "s1",
            "tool_input": ["questions": Array(repeating: one, count: count)]
        ]
    }

    @Test func aSingleQuestionGetsButtonsAndAnAnswer() throws {
        let request = try #require(ClaudeReplyRequest.request(from: question(options: ["Red", "Blue"]), replyPath: "/tmp/x.reply"))
        #expect(request.choices == ["Red", "Blue"])
        let output = try #require(try JSONSerialization.jsonObject(with: request.reply(choice: "Blue")) as? [String: Any])
        let specific = try #require(output["hookSpecificOutput"] as? [String: Any])
        #expect(specific["permissionDecision"] as? String == "allow")
        let updated = try #require(specific["updatedInput"] as? [String: Any])
        #expect(updated["answers"] as? [String: String] == ["Which colour?": "Blue"])
        #expect((updated["questions"] as? [[String: Any]])?.count == 1)
        // A pass, or a choice it does not offer, lets Claude Code ask as usual.
        #expect(request.reply(choice: nil).isEmpty)
        #expect(request.reply(choice: "Green").isEmpty)
    }

    @Test func onlySimpleQuestionsGetButtons() {
        #expect(ClaudeReplyRequest.request(from: question(options: ["A", "B"], multiSelect: true), replyPath: "p") == nil)
        #expect(ClaudeReplyRequest.request(from: question(options: ["A", "B"], count: 2), replyPath: "p") == nil)
        #expect(ClaudeReplyRequest.request(from: question(options: ["A", "B", "C", "D", "E"]), replyPath: "p") == nil)
    }

    @Test func permissionsAllowOrDeny() throws {
        let input: [String: Any] = [
            "hook_event_name": "PermissionRequest", "tool_name": "Bash",
            "tool_input": ["command": "rm -rf build\necho done"]
        ]
        #expect(ClaudeQuestionHook.question(from: input)?.title == "Claude needs you")
        #expect(ClaudeReplyRequest.permissionText(from: input) == "rm -rf build")
        let request = try #require(ClaudeReplyRequest.request(from: input, replyPath: "p"))
        #expect(request.choices == ["Allow", "Deny"])
        let deny = try #require(try JSONSerialization.jsonObject(with: request.reply(choice: "Deny")) as? [String: Any])
        let decision = (deny["hookSpecificOutput"] as? [String: Any])?["decision"] as? [String: Any]
        #expect(decision?["behavior"] as? String == "deny")
        let edit: [String: Any] = ["tool_name": "Edit", "tool_input": ["file_path": "/a/b/Notch.swift"]]
        #expect(ClaudeReplyRequest.permissionText(from: edit) == "Edit Notch.swift")
        // The drop-down shows it whole (spec CQ-10).
        #expect(ClaudeQuestionHook.request(from: input) == "rm -rf build\necho done")
        #expect(ClaudeReplyRequest.permissionRequest(from: edit) == "Edit /a/b/Notch.swift")
        #expect(ClaudeQuestionHook.requestText("1\n2\n\n3\n4\n5") == "1\n2\n3\n4")
        #expect(ClaudeQuestionHook.requestText(" \n") == nil)
    }

    @Test func theReplyHookWaitsAndAlwaysSucceeds() {
        #expect(ClaudeQuestionHook.replyCommand.contains("reply=1"))
        #expect(ClaudeQuestionHook.replyCommand.hasSuffix("exit 0"))
        #expect(ClaudeQuestionHook.sessionCommand.hasSuffix("exit 0"))
        #expect(ClaudeQuestionHook.hooks.filter { $0.timeout != nil }.count == 2)
    }

    private func event(_ name: String, _ id: String = "s1", folder: String = "/Users/x/Wingmate", at date: Date) -> ClaudeSessionEvent? {
        ClaudeSessionEvent(
            input: ["hook_event_name": name, "session_id": id, "cwd": folder, "prompt": "Fix the bug\nplease"],
            app: "com.microsoft.VSCode", date: date
        )
    }

    @Test func sessionsFollowTheirSteps() throws {
        let service = ClaudeSessionService()
        let start = Date()
        service.handle(try #require(event("SessionStart", at: start)))
        #expect(service.sessions.first?.state == .ready)
        #expect(service.sessions.first?.project == "Wingmate")
        service.handle(try #require(event("UserPromptSubmit", at: start)))
        #expect(service.sessions.first?.state == .working)
        #expect(service.sessions.first?.prompt == "Fix the bug please")
        service.asks(session: "s1", needsYou: false, at: start)
        #expect(service.sessions.first?.state == .asks)
        service.answered(session: "s1", at: start)
        #expect(service.sessions.first?.state == .working)
        service.handle(try #require(event("Stop", at: start)))
        #expect(service.sessions.first?.state == .finished)
        // Another session comes on top; ending one removes it.
        service.handle(try #require(event("UserPromptSubmit", "s2", folder: "/Users/x/Other", at: start)))
        #expect(service.sessions.map(\.id) == ["s2", "s1"])
        service.clearFinished()
        #expect(service.sessions.map(\.id) == ["s2"])
        service.handle(try #require(event("SessionEnd", "s2", at: start)))
        #expect(service.sessions.isEmpty)
    }

    @Test func quietSessionsAreForgotten() throws {
        let service = ClaudeSessionService()
        let old = Date(timeIntervalSinceNow: -ClaudeSessionService.forgetAfter - 60)
        service.handle(try #require(event("SessionStart", "old", at: old)))
        service.handle(try #require(event("SessionStart", "new", at: Date())))
        #expect(service.sessions.map(\.id) == ["new"])
        #expect(ClaudeSessionEvent(input: ["hook_event_name": "Stop"], app: nil, date: Date()) == nil)
    }

    /// Spec CS-34: an edit since your last prompt is found; a tool's result is not a prompt.
    @Test func theLastEditOfTheTurnIsRead() throws {
        let edit = #"[{"type":"tool_use","name":"Edit","input":{}}]"#, bash = #"[{"type":"tool_use","name":"Bash","input":{}}]"#
        let lines = [
            #"{"type":"user","message":{"content":"Fix it"}}"#,
            #"{"type":"assistant","timestamp":"2026-12-08T10:00:00.000Z","message":{"content":"# + edit + #"}}"#,
            #"{"type":"user","message":{"content":[{"type":"tool_result","content":"ok"}]}}"#,
            #"{"type":"assistant","timestamp":"2026-12-08T10:01:00.000Z","message":{"content":"# + bash + #"}}"#,
            #"{"type":"assistant","message":{"content":[{"type":"text","text":"Done."}]}}"#
        ]
        let found = try #require(ClaudeSessionActivity.lastEdit(in: lines.joined(separator: "\n")))
        #expect(found == ClaudeUsageParser.date(from: "2026-12-08T10:00:00.000Z"))
        // A new prompt after the edit: this turn edited nothing.
        let next = lines + [#"{"type":"user","message":{"content":"Thanks"}}"#]
        #expect(ClaudeSessionActivity.lastEdit(in: next.joined(separator: "\n")) == nil)
    }

    /// Spec CS-34: done after an edit, it waits for a deploy of its project that finished later.
    @Test func aDoneSessionAwaitsItsDeploy() {
        let service = ClaudeSessionService()
        let edit = Date(timeIntervalSince1970: 1_000_000)
        var session = ClaudeSession(id: "s", project: "Wingmate", state: .finished, since: edit, lastEvent: edit)
        #expect(!service.awaitsDeploy(session))
        session.editedAt = edit
        #expect(service.awaitsDeploy(session))
        var earlier = DeployProgress(project: "Wingmate", started: edit - 100, updated: edit - 50)
        earlier.finished = edit - 10
        var other = DeployProgress(project: "Other", started: edit, updated: edit)
        other.finished = edit + 60
        service.deploys = [earlier, other]
        #expect(service.awaitsDeploy(session))
        var running = DeployProgress(project: "Wingmate", started: edit + 10, updated: edit + 20)
        service.deploys.append(running)
        #expect(service.awaitsDeploy(session))
        running.finished = edit + 120
        service.deploys = [running]
        #expect(!service.awaitsDeploy(session))
        session.state = .working
        service.deploys = []
        #expect(!service.awaitsDeploy(session))
        let plain = ClaudeSession(id: "r", project: "P", state: .ready, since: edit, lastEvent: edit)
        let ring = IndicatorItem.sessionRings([plain], codex: nil)
        #expect(ring.first?.awaitsDeploy == false)
    }

    @Test func everySessionHasARingAndTheCurrentStaysWhenTrimmed() {
        let now = Date()
        let idle = ClaudeSession(id: "a", project: "A", state: .ready, since: now, lastEvent: now)
        let other = ClaudeSession(id: "b", project: "B", state: .ready, since: now, lastEvent: now)
        let busy = ClaudeSession(id: "c", project: "C", state: .working, since: now, lastEvent: now)
        let rings = IndicatorItem.sessionRings([idle, other, busy], codex: nil, now: now)
        #expect(rings.count == 3)
        #expect(rings.map(\.isCurrent) == [false, false, true])
        let shown = IndicatorItem.shownRings(rings, limit: 2)
        #expect(shown.count == 2 && shown.last?.isCurrent == true)
        #expect(IndicatorItem.shownRings(rings, limit: nil).count == 3)
        let items: [IndicatorItem] = [.sessions([idle, other, busy])]
        let fitted = IndicatorItem.fittingSessions(items, room: 1)
        guard case .sessions(_, _, _, let limit, _) = fitted[0] else { return #expect(Bool(false)) }
        #expect(limit == 1)
        // Each ring drops down only its own project's sessions (spec CL-37, CL-40).
        let ids = [idle, other, busy]
        #expect(IndicatorItem.project(atRingOffset: 1, in: ids) == "A")
        #expect(IndicatorItem.project(atRingOffset: IndicatorLayout.iconSegmentWidth + 3, in: ids) == "B")
        #expect(IndicatorItem.project(atRingOffset: 2 * IndicatorLayout.iconSegmentWidth + 3, in: ids) == "C")
        #expect(IndicatorItem.project(atRingOffset: 2 * IndicatorLayout.iconSegmentWidth, in: ids, joined: true) == "C")
        #expect(IndicatorItem.project(atRingOffset: 500, in: ids) == nil)
        #expect(IndicatorItem.focused(ids, on: "B").map(\.id) == ["b"])
        #expect(IndicatorItem.focused(ids, on: nil).count == 3)
        guard case .sessions(_, _, _, nil, _) = IndicatorItem.fittingSessions(items, room: nil)[0] else { return #expect(Bool(false)) }
    }

    @Test func oneRingPerProjectAndThePopupShowsItsProject() {
        let now = Date()
        let first = ClaudeSession(id: "a", project: "Wingmate", state: .finished, since: now, lastEvent: now)
        let other = ClaudeSession(id: "b", project: "Site", state: .ready, since: now, lastEvent: now)
        let second = ClaudeSession(id: "c", project: "Wingmate", state: .working, since: now, lastEvent: now)
        let all = [first, other, second]
        // Two sessions of one project share a ring, which shows the one at work (spec CL-40).
        let rings = IndicatorItem.sessionRings(all, codex: nil, now: now)
        #expect(rings.count == 2)
        #expect(rings.first?.state == .working && rings.first?.isCurrent == true)
        #expect(IndicatorItem.project(atRingOffset: 1, in: all) == "Wingmate")
        #expect(IndicatorItem.focused(all, on: "Wingmate").map(\.id) == ["a", "c"])
        // The drop-down a new session opened shows only its project (spec CL-41).
        let popped = IndicatorItem.focusingPopup([.sessions(all)], on: "Site")
        guard case .sessions(_, _, _, _, let focus) = popped[0] else { return #expect(Bool(false)) }
        #expect(focus == "Site")
        let kept = IndicatorItem.fittingSessions(popped, room: 1)
        guard case .sessions(_, _, _, _, let keptFocus) = kept[0] else { return #expect(Bool(false)) }
        #expect(keptFocus == "Site")
    }
}
