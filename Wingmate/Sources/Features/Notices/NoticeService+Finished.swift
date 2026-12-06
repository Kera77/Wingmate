import Foundation

extension NoticeService {
    /// A session step for the Sessions tab; a new prompt takes its "Claude finished" away (spec CS-3, CN-19).
    func handleSession(_ event: ClaudeSessionEvent) {
        sessions.handle(event)
        if event.kind == .prompt { promptGiven(session: event.sessionID, at: event.date) }
    }

    /// "Claude finished" from the Stop hook's link, with the session's name and the answer read
    /// off the main thread (spec CN-1, CN-20).
    func showClaudeFinished(_ url: URL) {
        guard var notice = ClaudeHook.notice(from: url, now: Date()) else { return }
        let input = ClaudeHook.hookInput(from: url)
        notice.sessionID = (input?["session_id"] as? String).flatMap { $0.isEmpty ? nil : $0 }
        guard let transcript = input?["transcript_path"] as? String else {
            showFinished(notice)
            return
        }
        // Claude also stops while background work is still running; that is not "finished".
        Task { [weak self] in
            let summary = await Task.detached { ClaudeTranscript.summary(ofFileAt: transcript) }.value
            let pending = summary.pending
            if pending.isEmpty {
                // The session may have worked in another folder than the one it was started in.
                let project = summary.project ?? notice.detail
                var shown = notice
                shown.detail = project
                shown.sessionName = summary.sessionName
                shown.answer = summary.answerLines
                self?.showFinished(shown)
            } else {
                DiagnosticsLog.append("claude-hook", "stopped with \(pending.count) background task(s) running: no notice")
            }
        }
    }

    /// "Claude finished", unless its session got a new prompt in the meantime (spec CN-19).
    func showFinished(_ finished: StickyNotice) {
        if let session = finished.sessionID, let prompted = promptedAt[session], prompted >= finished.date { return }
        show(finished)
    }

    /// A new prompt in a session takes its "Claude finished" away, on top or under it (spec CN-19).
    func promptGiven(session: String, at date: Date) {
        promptedAt[session] = date
        if promptedAt.count > 200, let oldest = promptedAt.min(by: { $0.value < $1.value }) { promptedAt[oldest.key] = nil }
        for shown in [notice, second].compactMap({ $0 }) where shown.sessionID == session && shown.isAIFinished {
            remove(shown)
        }
    }
}

extension NoticeService {
    /// Pops up unless set to Quiet (then only listed) or Off (spec E-44, E-45).
    func popsUp(_ notice: StickyNotice) -> Bool {
        guard let alert = notice.alert else { return true }
        let level = level(alert)
        if level == .quiet { listQuietly(notice) }
        return level == .popUp
    }
}
