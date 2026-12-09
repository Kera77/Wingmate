import AppKit
import Observation
import SwiftUI

/// GitHub Copilot CLI and Cursor sessions, from the files they write on this Mac (spec CS-35, CS-36).
/// Only the files' times and the project folder are read, never what was said.
enum OtherAgent: String, CaseIterable, Sendable {
    case copilot, cursor

    var title: String { self == .copilot ? "Copilot" : "Cursor" }
    var symbol: String { self == .copilot ? "chevron.left.forwardslash.chevron.right" : "cursorarrow.rays" }

    var folder: URL {
        let home = FileManager.default.homeDirectoryForCurrentUser
        return self == .copilot ? home.appendingPathComponent(".copilot/session-state")
            : home.appendingPathComponent(".cursor/projects")
    }

    var isInstalled: Bool { FileManager.default.fileExists(atPath: folder.path) }
}

struct OtherAgentSession: Identifiable, Equatable, Sendable {
    let id: String
    let agent: OtherAgent
    let project: String
    let lastWritten: Date

    /// Written within the last minute: a turn in progress.
    func isWorking(now: Date) -> Bool { now.timeIntervalSince(lastWritten) < 60 }
}

enum OtherAgentLogs {
    /// Sessions quiet for longer are left out.
    static let quietLimit: TimeInterval = 30 * 60

    nonisolated static func sessions(now: Date = Date()) -> [OtherAgentSession] {
        OtherAgent.allCases.filter(\.isInstalled).flatMap { sessions(of: $0, now: now) }
            .sorted { $0.lastWritten > $1.lastWritten }
    }

    nonisolated static func anyAtWork(now: Date = Date()) -> Bool {
        sessions(now: now).contains { $0.isWorking(now: now) }
    }

    nonisolated static func sessions(of agent: OtherAgent, now: Date) -> [OtherAgentSession] {
        let keys: [URLResourceKey] = [.contentModificationDateKey]
        let fileManager = FileManager.default
        switch agent {
        case .copilot:
            // ~/.copilot/session-state/<session>/events.jsonl
            let folders = (try? fileManager.contentsOfDirectory(at: agent.folder, includingPropertiesForKeys: nil)) ?? []
            return folders.compactMap { folder in
                let events = folder.appendingPathComponent("events.jsonl")
                guard let written = try? events.resourceValues(forKeys: Set(keys)).contentModificationDate,
                      now.timeIntervalSince(written) < quietLimit else { return nil }
                return OtherAgentSession(id: "copilot:" + folder.lastPathComponent, agent: agent,
                                         project: copilotProject(events) ?? "Copilot", lastWritten: written)
            }
        case .cursor:
            // ~/.cursor/projects/<project>/agent-transcripts/<session>…
            let projects = (try? fileManager.contentsOfDirectory(at: agent.folder, includingPropertiesForKeys: nil)) ?? []
            return projects.flatMap { project -> [OtherAgentSession] in
                let transcripts = project.appendingPathComponent("agent-transcripts")
                guard let files = fileManager.enumerator(at: transcripts, includingPropertiesForKeys: keys) else { return [] }
                return files.compactMap { $0 as? URL }.compactMap { file in
                    guard let written = try? file.resourceValues(forKeys: Set(keys)).contentModificationDate,
                          now.timeIntervalSince(written) < quietLimit else { return nil }
                    let session = file.deletingPathExtension().lastPathComponent
                    return OtherAgentSession(id: "cursor:" + session, agent: agent,
                                             project: cursorProject(project.lastPathComponent), lastWritten: written)
                }
            }
        }
    }

    /// The project folder's name, from the first "cwd" or "gitRoot" in the session's start.
    nonisolated static func copilotProject(_ events: URL) -> String? {
        guard let handle = try? FileHandle(forReadingFrom: events) else { return nil }
        defer { try? handle.close() }
        let data = (try? handle.read(upToCount: 32_768)) ?? Data()
        // Cut at 32 kB a character may be split: then read byte by byte.
        let head = String(bytes: data, encoding: .utf8) ?? String(bytes: data, encoding: .isoLatin1) ?? ""
        return projectName(inEvents: head)
    }

    nonisolated static func projectName(inEvents text: String) -> String? {
        guard let range = text.range(of: #""(gitRoot|cwd)"\s*:\s*"([^"]+)""#, options: .regularExpression) else { return nil }
        let match = String(text[range])
        guard let path = match.split(separator: "\"").last else { return nil }
        let name = URL(fileURLWithPath: String(path)).lastPathComponent
        return name.isEmpty ? nil : name
    }

    /// Cursor names a project's folder after its path with dashes: "Users-me-Code-app" is "app".
    nonisolated static func cursorProject(_ slug: String) -> String {
        slug.split(separator: "-").last.map(String.init) ?? slug
    }
}

/// Follows the two every 10 seconds while one is installed; tells when a session's turn ends (spec CS-36).
@MainActor
@Observable
final class OtherAgentService {
    static let shared = OtherAgentService()

    private(set) var sessions: [OtherAgentSession] = []
    @ObservationIgnored var announce: (StickyNotice) -> Void = { _ in }
    @ObservationIgnored private var poller: Poller?
    /// The sessions working at the last look.
    @ObservationIgnored private var working: Set<String> = []
    @ObservationIgnored private let defaults = UserDefaults.standard

    func tells(_ agent: OtherAgent) -> Bool {
        defaults.object(forKey: "tellsWhen\(agent.title)Finishes") as? Bool ?? true
    }

    func setTells(_ agent: OtherAgent, _ isOn: Bool) {
        defaults.set(isOn, forKey: "tellsWhen\(agent.title)Finishes")
    }

    func start() {
        guard poller == nil, OtherAgent.allCases.contains(where: \.isInstalled) else { return }
        poller = Poller.start(every: 10) { [weak self] in self?.refresh() }
    }

    private func refresh() {
        Task { [weak self] in
            let found = await Task.detached(priority: .utility) { OtherAgentLogs.sessions() }.value
            self?.update(found, now: Date())
        }
    }

    func update(_ found: [OtherAgentSession], now: Date) {
        let wasWorking = working
        working = Set(found.filter { $0.isWorking(now: now) }.map(\.id))
        for session in found where wasWorking.contains(session.id) && !session.isWorking(now: now) && tells(session.agent) {
            DiagnosticsLog.append("sessions", "\(session.agent.rawValue) finished")
            announce(StickyNotice(title: "\(session.agent.title) finished", detail: session.project, date: now,
                                  symbol: session.agent.symbol, sourceName: session.agent.title, alert: .aiFinished))
        }
        sessions = found
    }

    /// A click brings the agent's app forward: Cursor, or Terminal for the Copilot CLI.
    static func open(_ session: OtherAgentSession) {
        let identifier = session.agent == .cursor ? "com.todesktop.230313mzl4w4u92" : "com.apple.Terminal"
        guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: identifier) else { return }
        NSWorkspace.shared.openApplication(at: url, configuration: NSWorkspace.OpenConfiguration())
    }
}

/// Copilot and Cursor sessions under the Claude Code ones (spec CS-35).
struct OtherAgentRows: View {
    var service = OtherAgentService.shared

    var body: some View {
        TimelineView(.periodic(from: .now, by: 10)) { context in
            ForEach(service.sessions) { session in
                let working = session.isWorking(now: context.date)
                HStack(spacing: 10) {
                    Image(systemName: session.agent.symbol)
                        .font(.notch(size: 13, weight: .semibold))
                        .foregroundStyle(working ? Theme.blue : Color.white.level(0.6))
                        .frame(width: 22, height: 22)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(session.project).font(.notch(size: 12, weight: .semibold)).foregroundStyle(.white).lineLimit(1)
                        Text("\(session.agent.title) · \(working ? "Working" : "Finished")")
                            .font(.notch(size: 11)).foregroundStyle(Color.white.level(0.6)).lineLimit(1)
                    }
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .rowBox(radius: AppleStyle.corner(8), level: 0.07)
                .contentShape(Rectangle())
                .onTapGesture { OtherAgentService.open(session) }
            }
        }
    }
}
