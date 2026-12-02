import Foundation

extension BeeperService {
    func markRead(_ chatID: String) {
        guard chats.first(where: { $0.id == chatID })?.unread ?? 0 > 0 else { return }
        let last = messages[chatID]?.last?.id
        Task { [weak self] in
            do {
                try await BeeperAPI.markRead(chatID, through: last)
                self?.refresh()
            } catch {
                self?.actionFailed(error)
            }
        }
    }

    // MARK: - The card's tick, with undo (spec BP-29)

    /// Seconds the card shows "Marked as read" with an undo before the chat is read in Beeper.
    static let readUndoTime: Duration = .seconds(3)

    /// The card's tick: the chat looks read at once; Beeper hears of it after the undo time.
    func markReadFromCard(_ chatID: String) {
        guard pendingReadTasks[chatID] == nil else { return }
        pendingReads.insert(chatID)
        pendingReadTasks[chatID] = Task { [weak self] in
            try? await Task.sleep(for: Self.readUndoTime)
            guard !Task.isCancelled else { return }
            self?.commitRead(chatID)
        }
    }

    func undoRead(_ chatID: String) {
        pendingReadTasks[chatID]?.cancel()
        pendingReadTasks[chatID] = nil
        pendingReads.remove(chatID)
    }

    private func commitRead(_ chatID: String) {
        pendingReadTasks[chatID] = nil
        pendingReads.remove(chatID)
        guard let chat = chats.first(where: { $0.id == chatID }) else { return }
        readOverrides[chatID] = chat.lastActivity ?? ""
        let known = messages[chatID]?.last?.id
        Task { [weak self] in
            // Read up to the newest message: without one Beeper may leave the chat unread.
            var last = known
            if last == nil { last = try? await BeeperAPI.messages(in: chatID, limit: 5).last?.id }
            do {
                try await BeeperAPI.markRead(chatID, through: last)
                DiagnosticsLog.append("beeper", "marked read from the card (\(last == nil ? "no message id" : "up to the newest message"))")
                try? await Task.sleep(for: .milliseconds(800))
                self?.refresh()
            } catch {
                self?.readOverrides[chatID] = nil
                self?.actionFailed(error)
            }
        }
    }

    /// Overrides whose chat Beeper now counts read, or that got a newer message, are dropped.
    func pruneReadOverrides() {
        guard !readOverrides.isEmpty else { return }
        for (id, activity) in readOverrides {
            guard let chat = chats.first(where: { $0.id == id }) else {
                readOverrides[id] = nil
                continue
            }
            if chat.unread == 0 || (chat.lastActivity ?? "") != activity { readOverrides[id] = nil }
        }
    }
}
