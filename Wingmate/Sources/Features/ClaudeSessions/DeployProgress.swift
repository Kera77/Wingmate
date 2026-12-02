import Foundation

/// A deploy run by a Claude Code session, read from the events `scripts/deploy-status.sh`
/// writes (spec CS-16…CS-22).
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

    /// The release skill's steps (spec CS-16).
    static let stepNames = ["Checks", "Version bump", "Preflight", "Push and tag", "CI and release build", "Install", "Verify"]
    static let ciStep = 5
    static let installStep = 6
    /// Without a new step for this long (and not in CI) it looks stuck (spec CS-22).
    static let stallAfter: TimeInterval = 30 * 60
    /// "Deployed" stays this long (spec CS-21).
    static let doneShownFor: TimeInterval = 10 * 60
    /// The file goes after this long (spec CS-22).
    static let forgetAfter: TimeInterval = 12 * 3600

    var project: String
    var folder = ""
    var version = ""
    var isPublic = false
    var repo = ""
    var sha = ""
    var started: Date
    var updated: Date
    /// The step running now, 1…7 (0 before the first step).
    var step = 0
    /// When each step started.
    var stepStarts: [Int: Date] = [:]
    var error: String?
    var finished: Date?
    /// The commit's GitHub Actions runs (spec CS-20).
    var runs: [DeployCIRun] = []

    /// The events of one file, oldest first; nil without a `start`.
    static func parse(_ text: String, project: String) -> DeployProgress? {
        var progress: DeployProgress?
        for line in text.split(separator: "\n") {
            guard let data = line.data(using: .utf8),
                  let event = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let command = event["cmd"] as? String
            else { continue }
            let date = Date(timeIntervalSince1970: (event["t"] as? Double) ?? 0)
            if command == "start" {
                progress = DeployProgress(project: project, started: date, updated: date)
                progress?.version = event["version"] as? String ?? ""
                progress?.isPublic = event["kind"] as? String == "public"
                progress?.folder = event["folder"] as? String ?? ""
                progress?.repo = event["repo"] as? String ?? ""
            }
            guard var current = progress else { continue }
            current.updated = max(current.updated, date)
            if let sha = event["sha"] as? String, !sha.isEmpty { current.sha = sha }
            switch command {
            case "step":
                let step = (event["n"] as? Int) ?? 0
                guard (1...stepNames.count).contains(step) else { break }
                current.step = step
                current.stepStarts[step] = date
                current.error = nil
            case "fail":
                current.error = event["error"] as? String ?? "Failed"
            case "done":
                current.step = stepNames.count
                current.finished = date
            default:
                break
            }
            progress = current
        }
        return progress
    }

    /// Wingmate runs the deployed version: the install is done (spec CS-21).
    func installed(runningVersion: String) -> DeployProgress {
        guard finished == nil, error == nil, version == runningVersion, step <= Self.installStep else { return self }
        var next = self
        let date = updated
        for step in (max(step, 1))...Self.installStep where next.stepStarts[step] == nil { next.stepStarts[step] = date }
        next.step = Self.installStep + 1
        next.stepStarts[next.step] = next.stepStarts[next.step] ?? Date()
        return next
    }

    /// A failed CI or release run fails the deploy (spec CS-20).
    var failedRun: DeployCIRun? { step == Self.ciStep ? runs.first(where: \.failed) : nil }

    func phase(now: Date) -> Phase {
        if error != nil || failedRun != nil { return .failed }
        if finished != nil { return .deployed }
        if step != Self.ciStep, now.timeIntervalSince(updated) > Self.stallAfter { return .stalled }
        return .deploying
    }

    /// Shown with its session: while it runs, failed or stuck, and ten minutes after it is done.
    func isShown(now: Date) -> Bool {
        guard let finished else { return true }
        return now.timeIntervalSince(finished) < Self.doneShownFor
    }

    var isRunning: Bool { finished == nil && error == nil }

    /// "Deploy 1.20.1 (test) · 5/7 CI and release build · 4 min" (spec CS-18).
    func summary(now: Date) -> String {
        let name = "Deploy \(version) (\(isPublic ? "public" : "test"))"
        if let finished { return "\(name) · done in \(Self.duration(finished.timeIntervalSince(started)))" }
        guard step > 0 else { return name }
        let failure = error ?? failedRun.map { "\($0.label) failed" }
        let time = Self.duration(now.timeIntervalSince(stepStarts[step] ?? updated))
        return "\(name) · \(step)/\(Self.stepNames.count) " + (failure ?? "\(Self.stepNames[step - 1]) · \(time)")
    }

    enum StepState: Equatable, Sendable { case done, running, failed, waiting }

    /// One line per step, and the CI runs under step 5 (spec CS-19, CS-20).
    struct Line: Equatable, Sendable, Identifiable {
        let id: String
        let state: StepState
        let text: String
        var isRun = false
    }

    func lines(now: Date) -> [Line] {
        let failing = phase(now: now) == .failed
        var lines: [Line] = []
        for (offset, name) in Self.stepNames.enumerated() {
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
            if number == Self.ciStep, step == Self.ciStep {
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

    /// The newest run on `main` (CI) and on the tag (Release) from the Actions API's answer.
    static func parse(_ data: Data, tag: String) -> [DeployCIRun] {
        guard let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let runs = object["workflow_runs"] as? [[String: Any]]
        else { return [] }
        let dates = ISO8601DateFormatter()
        var found: [DeployCIRun] = []
        for (branch, label) in [("main", "CI"), (tag, "Release")] {
            guard let run = runs.first(where: { $0["head_branch"] as? String == branch }) else { continue }
            found.append(DeployCIRun(
                label: label, status: run["status"] as? String ?? "queued", conclusion: run["conclusion"] as? String,
                started: (run["run_started_at"] as? String).flatMap(dates.date(from:))
            ))
        }
        return found
    }
}
