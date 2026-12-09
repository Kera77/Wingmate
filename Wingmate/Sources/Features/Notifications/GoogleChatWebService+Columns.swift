import AppKit

/// The Google Chat tab in two columns, read from the native app's reader window (spec GW-42).
extension GoogleChatWebService: ChatColumnsSource {
    var appName: String { "Google Chat" }

    var columnChats: [TeamsChat] { (snapshot?.conversations ?? []).map(Self.columnChat) }

    /// A conversation as the list shows it: the Home list's last message with its sender.
    nonisolated static func columnChat(_ conversation: ChatWebConversation) -> TeamsChat {
        let preview = conversation.preview.map { _ in NotificationService.cardText(conversation) } ?? ""
        return TeamsChat(
            id: conversation.id, name: conversation.name, preview: preview,
            time: conversation.preview?.time ?? "", isUnread: conversation.isUnread
        )
    }

    func openAndRead(_ chatID: String) async -> [TeamsMessage]? {
        await openAndRead(conversationID: chatID)?.map { TeamsMessage(id: $0.id, sender: $0.sender, text: $0.text, isMine: $0.isMine) }
    }

    /// True once the reply showed up; the reader is back Home by then (spec GW-31, GW-40).
    func send(_ text: String, to chatID: String) async -> Bool {
        guard let conversation = snapshot?.conversations.first(where: { $0.id == chatID }),
              (try? await reply(text, to: conversation)) != nil
        else { return false }
        await replyConfirmation?.value
        return true
    }

    /// The tick (spec GW-40).
    func markRead(_ chatID: String) {
        guard let conversation = snapshot?.conversations.first(where: { $0.id == chatID }) else { return }
        markReadInReader(conversation)
    }

    /// The app in front, the conversation open in the window the owner sees (spec GW-39).
    func openInApp(chat id: String?) {
        guard let pid = Self.webAppPID() else { return }
        NSRunningApplication(processIdentifier: pid)?.activate()
        guard let id else { return }
        let hint = windowTokenHint
        Task.detached {
            try? await Task.sleep(for: .milliseconds(300))
            _ = GoogleChatWebReader.open(id, pid: pid, windowToken: hint, shown: true)
        }
    }
}
