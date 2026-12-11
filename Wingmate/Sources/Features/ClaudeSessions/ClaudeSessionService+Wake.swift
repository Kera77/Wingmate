import Foundation

extension ClaudeSessionService {
    /// A session swiped away stays away until it ends or gets a new prompt (spec CL-47).
    func staysHidden(_ event: ClaudeSessionEvent) -> Bool {
        guard hiddenSessions[event.sessionID] != nil else { return false }
        if event.kind == .prompt || event.kind == .end { hiddenSessions[event.sessionID] = nil }
        return event.kind != .prompt
    }

    /// A stopped session whose transcript goes on with a tool call works again, though no prompt
    /// came (woken by its background task): its green tick turns back to working (spec CL-48).
    func wakeStopped() {
        for session in sessions where [.finished, .background].contains(session.state) {
            guard let path = session.transcript,
                  let written = (try? FileManager.default.attributesOfItem(atPath: path))?[.modificationDate] as? Date,
                  written > session.lastEvent.addingTimeInterval(5)
            else { continue }
            Task { [weak self] in
                let reading = await Task.detached(priority: .utility) { ClaudeSessionActivity.read(fileAt: path) }.value
                guard let self, let activity = reading.activity else { return }
                self.update(session.id) { row in
                    guard [.finished, .background].contains(row.state) else { return }
                    self.set(&row, .working, at: written)
                    row.lastEvent = written
                    row.activity = activity
                }
                self.followActivity()
            }
        }
    }

    /// A new session drops the usage down with the sessions (spec CS-7), unless turned off (CS-8).
    /// A session found running before is not new: its hook row takes its place (spec CS-9).
    func takeFoundPlace(of event: ClaudeSessionEvent) {
        let isKnown = sessions.contains { $0.id == event.sessionID }
        let found = isKnown ? nil : sessions.first { $0.pid != nil && $0.app == event.app && $0.project == Self.projectName(event.folder) }
        if let found { sessions.removeAll { $0.id == found.id } }
        if [.start, .prompt].contains(event.kind), !isKnown, found == nil, popupEnabled() {
            showPopup(at: event.date, project: Self.projectName(event.folder))
        }
    }

    func clearFinished() {
        sessions.removeAll { $0.state == .finished }
    }

    var hasFinished: Bool { sessions.contains { $0.state == .finished } }
}
