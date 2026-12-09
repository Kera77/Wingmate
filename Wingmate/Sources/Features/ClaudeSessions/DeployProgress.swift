import Foundation

/// A deploy, any project's, with its own steps, read from the events `wingmate-deploy`
/// (`scripts/deploy-status.sh`) writes (spec CS-16…CS-22, CS-24).
struct DeployProgress: Equatable, Sendable {
    enum Phase: Equatable, Sendable {
        case deploying, deployed, failed, stalled

        var title: String {
            switch self {
            case .deploying: "Deploying"
            case .deployed: "Deployed"
            case .failed: "Deploy failed"
            case .stalled: "Deploy stalled?"
            }
        }
    }

    /// The steps of a file in the old form, `start <version> <test|public>` (spec CS-25).
    static let legacySteps = ["Checks", "Version bump", "Preflight", "Push and tag", "CI and release build", "Install", "Verify"]
    /// Without a new step for this long (and not in CI) it looks stuck (spec CS-22).
    static let stallAfter: TimeInterval = 30 * 60
    /// "Deployed" stays this long (spec CS-21).
    static let doneShownFor: TimeInterval = 10 * 60
    /// A failed deploy (its `fail`) goes this long after it failed (spec CS-37).
    static let failedShownFor: TimeInterval = 5 * 60
    /// On the usage ring only this long, then the usage is back (spec CL-24).
    static let doneOnRingFor: TimeInterval = 60
    /// The file goes after this long (spec CS-22).
    static let forgetAfter: TimeInterval = 12 * 3600

    var project: String
    var folder = ""
    /// "Deploy 1.20.1 (test)", or what the caller named it (spec CS-24).
    var title = "Deploy"
    /// The steps' names, given at the start or learnt from the steps (spec CS-24).
    var stepNames: [String] = []
    /// The steps during which the commit's GitHub Actions runs are followed (spec CS-20, CS-24).
    var ciSteps: Set<Int> = []
    /// The AI that runs it, whose usage ring shows it (spec CL-23, CS-25).
    var agent: AIProvider = .claude
    var repo = ""
    var sha = ""
    var started: Date
    var updated: Date
    /// The step running now, 1…stepCount (0 before the first step).
    var step = 0
    /// When each step started.
    var stepStarts: [Int: Date] = [:]
    var error: String?
    var finished: Date?
    /// The commit's GitHub Actions runs (spec CS-20).
    var runs: [DeployCIRun] = []

    var stepCount: Int { stepNames.count }

    /// "1.20.1" from the title, for the install check (spec CS-21).
    var version: String {
        guard let range = title.range(of: #"\d+\.\d+(\.\d+)*"#, options: .regularExpression) else { return "" }
        return String(title[range])
    }

    /// The events of one file, oldest first; nil without a `start`.
    static func parse(_ text: String, project: String) -> DeployProgress? {
        var progress: DeployProgress?
        for line in text.split(separator: "\n") {
            guard let data = line.data(using: .utf8),
                  let event = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let command = event["cmd"] as? String
            else { continue }
            let date = Date(timeIntervalSince1970: (event["t"] as? Double) ?? 0)
            if command == "start" { progress = started(event, project: project, at: date) }
            guard var current = progress else { continue }
            current.updated = max(current.updated, date)
            if let sha = event["sha"] as? String, !sha.isEmpty { current.sha = sha }
            switch command {
            case "step":
                current.apply(step: event, at: date)
            case "fail":
                current.error = event["error"] as? String ?? "Failed"
            case "done":
                current.step = max(current.stepCount, current.step)
                current.finished = date
            default:
                break
            }
            progress = current
        }
        return progress
    }

    private static func started(_ event: [String: Any], project: String, at date: Date) -> DeployProgress {
        var progress = DeployProgress(project: project, started: date, updated: date)
        progress.folder = event["folder"] as? String ?? ""
        progress.repo = event["repo"] as? String ?? ""
        progress.agent = event["agent"] as? String == "codex" ? .chatgpt : .claude
        if let title = event["title"] as? String {
            progress.title = title.isEmpty ? "Deploy" : title
            progress.stepNames = (event["steps"] as? [String]) ?? []
        } else {
            // The old form (spec CS-25).
            let kind = event["kind"] as? String == "public" ? "public" : "test"
            progress.title = "Deploy \(event["version"] as? String ?? "") (\(kind))"
            progress.stepNames = legacySteps
            progress.ciSteps = [5]
        }
        return progress
    }

    /// A step by number, or the next one by name; a name given replaces the planned one (spec CS-24).
    private mutating func apply(step event: [String: Any], at date: Date) {
        let number = (event["n"] as? Int) ?? step + 1
        guard (1...99).contains(number) else { return }
        while stepNames.count < number { stepNames.append("Step \(stepNames.count + 1)") }
        if let name = event["name"] as? String, !name.isEmpty { stepNames[number - 1] = name }
        if event["ci"] as? Bool == true { ciSteps.insert(number) }
        step = number
        stepStarts[number] = date
        error = nil
    }

    /// Wingmate runs the deployed version: the install is done (spec CS-21).
    func installed(runningVersion: String) -> DeployProgress {
        guard project == "Wingmate", let index = stepNames.firstIndex(of: "Install") else { return self }
        let installStep = index + 1
        guard finished == nil, error == nil, version == runningVersion, step <= installStep, installStep < stepCount
        else { return self }
        var next = self
        let date = updated
        for step in (max(step, 1))...installStep where next.stepStarts[step] == nil { next.stepStarts[step] = date }
        next.step = installStep + 1
        next.stepStarts[next.step] = next.stepStarts[next.step] ?? Date()
        return next
    }

    /// A failed CI or release run fails the deploy (spec CS-20).
    var failedRun: DeployCIRun? { isInCI ? runs.first(where: \.failed) : nil }

    /// The running step follows GitHub Actions (spec CS-20, CS-24).
    var isInCI: Bool { ciSteps.contains(step) }

    func phase(now: Date) -> Phase {
        if error != nil || failedRun != nil { return .failed }
        if finished != nil { return .deployed }
        if !isInCI, now.timeIntervalSince(updated) > Self.stallAfter { return .stalled }
        return .deploying
    }

    /// Shown with its session: while it runs or is stuck, five minutes after it failed, and ten
    /// minutes after it is done.
    func isShown(now: Date) -> Bool {
        if finished == nil, error != nil { return now.timeIntervalSince(updated) < Self.failedShownFor }
        guard let finished else { return true }
        return now.timeIntervalSince(finished) < Self.doneShownFor
    }

    /// On the usage ring: as with its session, but only a minute once done (spec CL-24).
    func isOnRing(now: Date) -> Bool {
        if finished == nil, error != nil { return isShown(now: now) }
        guard let finished else { return true }
        return now.timeIntervalSince(finished) < Self.doneOnRingFor
    }

    var isRunning: Bool { finished == nil && error == nil }

    /// "Deploy 1.20.1 (test) · 5/7 CI and release build · 4 min" (spec CS-18, CS-24).
    func summary(now: Date) -> String {
        let name = title
        if let finished { return "\(name) · done in \(Self.duration(finished.timeIntervalSince(started)))" }
        guard step > 0 else { return name }
        let failure = error ?? failedRun.map { "\($0.label) failed" }
        let time = Self.duration(now.timeIntervalSince(stepStarts[step] ?? updated))
        let stepName = stepNames.indices.contains(step - 1) ? stepNames[step - 1] : "Step \(step)"
        return "\(name) · \(step)/\(stepCount) " + (failure ?? "\(stepName) · \(time)")
    }

    enum StepState: Equatable, Sendable { case done, running, failed, waiting }

    /// One line per step, and the CI runs under the CI step (spec CS-19, CS-20).
    struct Line: Equatable, Sendable, Identifiable {
        let id: String
        let state: StepState
        let text: String
        var isRun = false
    }

    func lines(now: Date) -> [Line] {
        let failing = phase(now: now) == .failed
        var lines: [Line] = []
        for (offset, name) in stepNames.enumerated() {
            let number = offset + 1
            let state: StepState = finished != nil || number < step ? .done
                : number == step ? (failing ? .failed : .running) : .waiting
            var text = name
            if state == .done, let start = stepStarts[number] {
                let end = stepStarts[number + 1] ?? finished ?? start
                text += " · " + Self.duration(end.timeIntervalSince(start))
            } else if state == .running {
                text += " · " + Self.duration(now.timeIntervalSince(stepStarts[number] ?? updated))
            } else if state == .failed {
                text += " · " + (error ?? failedRun.map { "\($0.label) failed" } ?? "failed")
            }
            lines.append(Line(id: "step\(number)", state: state, text: text))
            if number == step, isInCI {
                lines += runs.map { Line(id: "run" + $0.label, state: $0.stepState, text: $0.text(now: now), isRun: true) }
            }
        }
        return lines
    }

    /// "40 s", "4 min", "1 h 5 min".
    static func duration(_ seconds: TimeInterval) -> String {
        let seconds = max(0, Int(seconds))
        if seconds < 60 { return "\(seconds) s" }
        let minutes = seconds / 60
        if minutes < 60 { return "\(minutes) min" }
        return minutes % 60 == 0 ? "\(minutes / 60) h" : "\(minutes / 60) h \(minutes % 60) min"
    }
}

/// One GitHub Actions run of the deployed commit: the main branch's CI or the tag's release (spec CS-20).
struct DeployCIRun: Equatable, Sendable {
    let label: String
    let status: String
    let conclusion: String?
    let started: Date?

    var failed: Bool { ["failure", "timed_out", "startup_failure"].contains(conclusion ?? "") }
    var cancelled: Bool { conclusion == "cancelled" }

    var stepState: DeployProgress.StepState {
        if failed { return .failed }
        if status == "completed" { return cancelled ? .waiting : .done }
        return status == "in_progress" ? .running : .waiting
    }

    func text(now: Date) -> String {
        if status != "completed" {
            guard status == "in_progress" else { return "\(label) · queued" }
            return "\(label) · running " + DeployProgress.duration(now.timeIntervalSince(started ?? now))
        }
        if cancelled { return "\(label) · cancelled, rerun?" }
        return "\(label) · " + (conclusion == "success" ? "passed" : (conclusion ?? "done"))
    }

    /// The newest run of each workflow, named after it, from the Actions API's answer (spec CS-24).
    static func parse(_ data: Data) -> [DeployCIRun] {
        guard let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let runs = object["workflow_runs"] as? [[String: Any]]
        else { return [] }
        let dates = ISO8601DateFormatter()
        var found: [DeployCIRun] = []
        // Newest first in the answer: the first run of a workflow is its latest.
        for run in runs {
            let label = run["name"] as? String ?? "CI"
            guard !found.contains(where: { $0.label == label }) else { continue }
            found.append(DeployCIRun(
                label: label, status: run["status"] as? String ?? "queued", conclusion: run["conclusion"] as? String,
                started: (run["run_started_at"] as? String).flatMap(dates.date(from:))
            ))
        }
        return found
    }
}
