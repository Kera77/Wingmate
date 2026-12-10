import Foundation

/// Deploys run by Claude Code sessions, read from `scripts/deploy-status.sh`'s files (spec CS-16…CS-23).
extension ClaudeSessionService {
    nonisolated static var deployFolder: URL {
        FileManager.default.homeDirectoryForCurrentUser.appending(path: "Library/Application Support/Wingmate/Deploys")
    }

    /// The sessions with their deploys; a deploy without a session gets a row of its own on top (spec CS-17).
    func withDeploys(now: Date = Date()) -> [ClaudeSession] {
        Self.attach(deploys.filter { $0.isShown(now: now) }, to: sessions).map { session in
            var session = session
            session.awaitsDeploy = awaitsDeploy(session)
            return session
        }
    }

    /// Done after editing files, and no deploy of its project finished since (spec CS-34).
    func awaitsDeploy(_ session: ClaudeSession) -> Bool {
        guard let edit = session.editedAt, [.ready, .finished].contains(session.state) else { return false }
        return !deploys.contains { $0.project == session.project && ($0.finished ?? .distantPast) > edit }
    }

    /// A deploy goes to the working session of its project (the newest), else to its newest session.
    nonisolated static func attach(_ deploys: [DeployProgress], to sessions: [ClaudeSession]) -> [ClaudeSession] {
        var rows = sessions
        var orphans: [ClaudeSession] = []
        for deploy in deploys {
            let same = rows.indices.filter { rows[$0].project == deploy.project && rows[$0].deploy == nil }
            if let index = same.first(where: { rows[$0].state == .working }) ?? same.first {
                rows[index].deploy = deploy
            } else {
                var row = ClaudeSession(
                    id: "deploy:" + deploy.project, project: deploy.project, app: nil, state: .ready,
                    since: deploy.started, lastEvent: deploy.updated
                )
                row.deploy = deploy
                orphans.append(row)
            }
        }
        return orphans + rows
    }

    /// Reads the files at launch, then every few seconds while a deploy runs (spec CS-16).
    func startDeploys() {
        guard deployTask == nil else { return }
        deployTask = Task { [weak self] in
            while !Task.isCancelled {
                guard let self else { return }
                await self.reloadDeploys()
                let running = self.deploys.contains(where: \.isRunning)
                try? await Task.sleep(for: .seconds(running ? 5 : 30))
            }
        }
    }

    /// The `wingmate://claude-deploy` link: a step was written.
    func deployChanged() {
        Task { await reloadDeploys() }
        startDeploys()
    }

    func reloadDeploys(now: Date = Date()) async {
        let folder = Self.deployFolder
        let read = await Task.detached(priority: .utility) { Self.readDeploys(in: folder, now: now) }.value
        let version = AppInfo.version
        var next = read.map { $0.installed(runningVersion: version) }
        for index in next.indices {
            next[index].runs = deploys.first { $0.project == next[index].project && $0.sha == next[index].sha }?.runs ?? []
        }
        if next != deploys { deploys = next }
        logSteps(now: now)
        for deploy in deploys where deploy.isRunning && deploy.isInCI {
            await checkCI(of: deploy, now: now)
        }
    }

    /// Dismiss deploy (spec CS-22).
    func dismissDeploy(_ project: String) {
        try? FileManager.default.removeItem(at: Self.deployFolder.appending(path: project + ".jsonl"))
        deploys.removeAll { $0.project == project }
    }

    /// Every file, parsed; a file quiet for twelve hours is removed (spec CS-22).
    nonisolated static func readDeploys(in folder: URL, now: Date) -> [DeployProgress] {
        let files = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? []
        return files.filter { $0.pathExtension == "jsonl" }.sorted { $0.path < $1.path }.compactMap { file in
            guard let text = try? String(contentsOf: file, encoding: .utf8),
                  let deploy = DeployProgress.parse(text, project: file.deletingPathExtension().lastPathComponent)
            else { return nil }
            if now.timeIntervalSince(deploy.updated) > DeployProgress.forgetAfter {
                try? FileManager.default.removeItem(at: file)
                return nil
            }
            return deploy
        }
    }

    // MARK: - CI (spec CS-20)

    /// At most once a minute per deploy.
    private func checkCI(of deploy: DeployProgress, now: Date) async {
        guard !deploy.repo.isEmpty, !deploy.sha.isEmpty,
              now.timeIntervalSince(lastCICheck[deploy.project] ?? .distantPast) >= 60
        else { return }
        lastCICheck[deploy.project] = now
        let path = "repos/\(deploy.repo)/actions/runs?head_sha=\(deploy.sha)&per_page=20"
        guard let data = await Self.actionsRuns(path: path) else { return }
        let runs = DeployCIRun.parse(data)
        guard let index = deploys.firstIndex(where: { $0.project == deploy.project && $0.sha == deploy.sha }),
              deploys[index].runs != runs
        else { return }
        deploys[index].runs = runs
        logSteps(now: now)
    }

    /// Through `gh` when it is installed (works for private repositories too), else the public API.
    nonisolated static func actionsRuns(path: String) async -> Data? {
        let ghPath = ["/opt/homebrew/bin/gh", "/usr/local/bin/gh"].first { FileManager.default.isExecutableFile(atPath: $0) }
        if let ghPath {
            let output = await Task.detached(priority: .utility) { () -> Data? in
                let process = Process()
                process.executableURL = URL(fileURLWithPath: ghPath)
                process.arguments = ["api", path]
                let pipe = Pipe()
                process.standardOutput = pipe
                process.standardError = FileHandle.nullDevice
                guard (try? process.run()) != nil else { return nil }
                let data = pipe.fileHandleForReading.readDataToEndOfFile()
                process.waitUntilExit()
                return process.terminationStatus == 0 ? data : nil
            }.value
            if let output { return output }
        }
        guard let url = URL(string: "https://api.github.com/" + path) else { return nil }
        var request = URLRequest(url: url, timeoutInterval: 15)
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        request.setValue("Wingmate", forHTTPHeaderField: "User-Agent")
        guard let (data, response) = try? await URLSession.shared.data(for: request),
              (response as? HTTPURLResponse)?.statusCode == 200
        else { return nil }
        return data
    }

    /// Only the step's number and how it stands (spec CS-23).
    private func logSteps(now: Date) {
        for deploy in deploys {
            let phase = deploy.phase(now: now)
            let runs = deploy.runs.map { "\($0.label)=\($0.conclusion ?? $0.status)" }.joined(separator: ",")
            let line = "step \(deploy.step)/\(deploy.stepCount) \(phase.title)" + (runs.isEmpty ? "" : " \(runs)")
            guard loggedDeploySteps[deploy.project] != line else { continue }
            loggedDeploySteps[deploy.project] = line
            DiagnosticsLog.append("claude-hook", "deploy " + line)
        }
    }
}

// MARK: - The usage ring (spec CL-23)

extension ClaudeSessionService {
    /// The deploy an AI's ring shows: the newest started of those still shown.
    func ringDeploy(for provider: AIProvider, now: Date = Date()) -> DeployProgress? {
        deploys.filter { $0.agent == provider && $0.isOnRing(now: now) }.max { $0.started < $1.started }
    }

    /// The AIs with a deploy on their ring: shown below 70 % and after the X too.
    func deployingAIs(now: Date = Date()) -> Set<AIProvider> {
        Set(deploys.filter { $0.isOnRing(now: now) }.map(\.agent))
    }
}

extension ClaudeSession {
    var deployPhase: DeployProgress.Phase? { deploy?.phase(now: Date()) }
}

extension ClaudeSession {
    /// The state's title while done but not deployed (spec CS-34).
    static let notDeployedTitle = "Ready · not deployed"
}

extension ClaudeSessionService {
    /// A session's X or swipe under the notch (spec CL-39): a deploy-only row drops its deploy.
    func removeFromNotch(_ session: ClaudeSession) {
        if session.id.hasPrefix("deploy:"), let deploy = session.deploy {
            dismissDeploy(deploy.project)
        } else {
            remove(session.id)
        }
    }
}
