import SwiftUI

/// The Teams tab: the web Teams' unread chats, a card with the last messages and a reply field
/// (spec MT-3, MT-4); the Teams notifications when the page can't be read.
struct TeamsTabView: View {
    var teams: TeamsService
    var service: NotificationService
    var isActive = false

    @State private var selected: String?
    @State private var width: CGFloat = 0

    var body: some View {
        if teams.state == .reading, let snapshot = teams.snapshot {
            // The list and the unread cards slide into each other, like Beeper's (spec MT-19).
            ZStack {
                if teams.showsChatList {
                    list(snapshot).transition(.opacity.combined(with: .move(edge: .leading)))
                } else {
                    TeamsUnreadCards(teams: teams, chats: snapshot.unread, isActive: isActive, toggle: listToggle) { chat in
                        selected = chat.id
                        teams.showsChatList = true
                    }
                    .transition(.opacity.combined(with: .move(edge: .trailing)))
                }
            }
            .animation(Motion.quick, value: teams.showsChatList)
        } else {
            NotificationsFeatureView(
                service: service, isActive: isActive,
                include: { TeamsTabView.isTeams($0) },
                leading: AnyView(hint)
            )
        }
    }

    nonisolated static func isTeams(_ notification: AppNotification) -> Bool {
        TeamsPage.isTeamsHost(notification.site) || notification.appIdentifier.lowercased().contains("teams")
    }

    private var hint: some View {
        Text(hintText)
            .font(.notch(size: 11))
            .foregroundStyle(Color.white.level(0.5))
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 14)
            .padding(.bottom, 4)
    }

    private var hintText: String {
        switch teams.state {
        case .off: "Reading Teams is off (Settings › Chats › Teams)."
        case .noAccess: "Teams needs Accessibility access (Settings › Chats)."
        case .notFound, .reading:
            NSRunningApplication.runningApplications(withBundleIdentifier: TeamsWebReader.appID).isEmpty
                ? "Open Teams in a browser window of its own to read and answer chats here."
                : "Open the Teams window to read and answer chats here."
        case .backgroundTab: "Teams is in a background tab: Settings › Chats › Teams can move it to a window of its own."
        }
    }

    private var listToggle: some View {
        Button {
            teams.showsChatList.toggle()
        } label: {
            Image(systemName: "sidebar.left").foregroundStyle(Color.white.level(teams.showsChatList ? 0.9 : 0.55))
        }
        .buttonStyle(.notch)
        .help(teams.showsChatList ? "Hide the chat list" : "Show the chats")
        .accessibilityLabel(teams.showsChatList ? "Hide the chat list" : "Show the chats")
    }

    /// Like Beeper's tab: the chats on the left, the chosen one's messages and reply on the right (spec MT-16).
    private func list(_ snapshot: TeamsSnapshot) -> some View {
        let chats = Self.ordered(snapshot.chats)
        let chosen = chats.first { $0.id == selected } ?? chats.first
        return HStack(spacing: 0) {
            ScrollView(.vertical) {
                VStack(spacing: 2) {
                    if snapshot.unread.isEmpty {
                        Text("No unread Teams chats")
                            .font(.notch(size: 11, weight: .semibold))
                            .foregroundStyle(Color.white.level(0.5))
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, 8)
                            .padding(.bottom, 4)
                    }
                    ForEach(chats) { chat in
                        Button { selected = chat.id } label: { TeamsChatRow(chat: chat, isSelected: chat.id == chosen?.id) }
                            .buttonStyle(.notch)
                            .contextMenu {
                                if chat.isUnread { Button("Mark as Read") { teams.markRead(chat.id) } }
                            }
                            .wholePoints()
                    }
                }
                .padding(.horizontal, 8)
                .padding(.bottom, 8)
            }
            .scrollIndicators(.never)
            .frame(width: Responsive.share(0.34, of: width, in: 170...300))
            Rectangle().fill(Color.white.level(0.1)).frame(width: 1)
            if let chosen, isActive {
                TeamsConversation(teams: teams, chat: chosen) { listToggle }
                    .id(chosen.id)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            } else {
                Color.clear.frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .readWidth($width)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    /// The @mentions, then the unread chats, then the rest, at most 30 (spec MT-16).
    nonisolated static func ordered(_ chats: [TeamsChat]) -> [TeamsChat] {
        let rank: (TeamsChat) -> Int = { $0.isMention ? 0 : $0.isUnread ? 1 : 2 }
        return Array(chats.enumerated().sorted { (rank($0.element), $0.offset) < (rank($1.element), $1.offset) }.map(\.element).prefix(30))
    }
}

/// A chat in the list: name, last message, time (spec MT-16).
private struct TeamsChatRow: View {
    let chat: TeamsChat
    let isSelected: Bool

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            if chat.isMention {
                Text("@")
                    .font(.notch(size: 12, weight: .bold))
                    .foregroundStyle(Theme.red)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(chat.name)
                    .font(.notch(size: 12, weight: chat.isUnread ? .bold : .semibold))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                if !chat.preview.isEmpty {
                    Text(chat.preview)
                        .font(.notch(size: 11))
                        .foregroundStyle(Color.white.level(chat.isUnread ? 0.8 : 0.55))
                        .lineLimit(1)
                }
            }
            Spacer(minLength: 4)
            VStack(alignment: .trailing, spacing: 4) {
                Text(chat.time)
                    .font(.notch(size: 10))
                    .foregroundStyle(Color.white.level(0.5))
                if chat.isUnread { Circle().fill(Theme.blue).frame(width: 7, height: 7) }
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: Theme.Radius.medium, style: .continuous)
                .fill(isSelected ? Color.white.level(0.12) : .clear)
        )
        .contentShape(Rectangle())
    }
}

/// The unread chats as cards when the list is hidden (spec MT-19): a click opens one with its last
/// messages and reply field, one at a time (Teams shows one chat); the arrow opens it with the list.
private struct TeamsUnreadCards<Toggle: View>: View {
    var teams: TeamsService
    let chats: [TeamsChat]
    let isActive: Bool
    let toggle: Toggle
    let openInList: (TeamsChat) -> Void

    @State private var expanded: String?

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                toggle
                Text("Unread").font(.notch(size: 13, weight: .semibold))
                Spacer()
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 12)
            .frame(height: 34)
            if chats.isEmpty {
                EmptyStateView(symbol: "checkmark.bubble", text: "No unread Teams chats")
            } else {
                ScrollView(.vertical) {
                    VStack(spacing: 6) {
                        ForEach(chats) { chat in card(chat).wholePoints() }
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 4)
                }
                .scrollIndicators(.never)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    private func card(_ chat: TeamsChat) -> some View {
        let isOpen = isActive && (expanded == chat.id || chats.count == 1)
        return VStack(spacing: 0) {
            HStack(spacing: 4) {
                Button {
                    withAnimation(Motion.quick) { expanded = expanded == chat.id ? nil : chat.id }
                } label: {
                    TeamsChatRow(chat: chat, isSelected: false)
                }
                .buttonStyle(.notch)
                // The same tick as the other chats' cards (spec MT-20).
                NotificationHeaderButton(symbol: "checkmark", help: "Mark as read") {
                    withAnimation(Motion.quick) { teams.markRead(chat.id) }
                }
                    .accessibilityLabel("Mark \(chat.name) as read")
                Button { openInList(chat) } label: { Image(systemName: "arrow.up.left.and.arrow.down.right") }
                    .buttonStyle(.notch)
                    .help("Open with the chat list")
                    .accessibilityLabel("Open with the chat list")
            }
            if isOpen {
                TeamsConversation(teams: teams, chat: chat, showsTitle: false) { EmptyView() }
                    .id(chat.id)
                    .frame(height: 240)
                    .transition(.opacity)
            }
        }
        .padding(.trailing, 6)
        .background(RoundedRectangle(cornerRadius: Theme.Radius.large, style: .continuous).fill(Color.white.level(0.06)))
    }
}

/// The chosen chat, opened in Teams while shown: its last messages and a reply field (spec MT-4, MT-16).
private struct TeamsConversation<Leading: View>: View {
    var teams: TeamsService
    let chat: TeamsChat
    var showsTitle = true
    @ViewBuilder let leading: () -> Leading

    @State private var messages: [TeamsMessage]?
    @State private var isLoading = true

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if showsTitle { title }
            ScrollViewReader { proxy in
                ScrollView(.vertical) {
                    messageList.padding(.bottom, 2)
                }
                .scrollIndicators(.never)
                .defaultScrollAnchor(.bottom)
                .onChange(of: messages?.count) { _, _ in proxy.scrollTo("end", anchor: .bottom) }
            }
            .frame(maxHeight: .infinity)
            TeamsReplyField(teams: teams, chat: chat) { load() }
        }
        .padding(.horizontal, 12)
        .padding(.bottom, 10)
        .task { load() }
    }

    private var title: some View {
        HStack(spacing: 8) {
            leading()
            Text(chat.name)
                .font(.notch(size: 13, weight: .semibold))
                .foregroundStyle(.white)
                .lineLimit(1)
            Spacer(minLength: 6)
            Button("Open in Teams") { teams.openInBrowser(chat: chat.id) }
                .buttonStyle(.notch)
                .font(.notch(size: 11, weight: .semibold))
                .foregroundStyle(Theme.blue)
        }
    }

    @ViewBuilder private var messageList: some View {
        if let messages {
            let shown = Array(messages.suffix(20))
            VStack(alignment: .leading, spacing: 4) {
                ForEach(Array(shown.enumerated()), id: \.element.id) { index, message in
                    TeamsMessageLine(message: message, showsSender: index == 0 || shown[index - 1].sender != message.sender)
                }
                Color.clear.frame(height: 1).id("end")
            }
        } else if isLoading {
            ProgressView().controlSize(.small).frame(maxWidth: .infinity)
        } else {
            Text("Couldn't open this chat in Teams.")
                .font(.notch(size: 11))
                .foregroundStyle(Color.white.level(0.5))
        }
    }

    private func load() {
        isLoading = true
        Task {
            let read = await teams.openAndRead(chat.id)
            messages = read
            isLoading = false
        }
    }
}

private struct TeamsMessageLine: View {
    let message: TeamsMessage
    let showsSender: Bool

    var body: some View {
        VStack(alignment: message.isMine ? .trailing : .leading, spacing: 1) {
            if showsSender, let sender = message.sender {
                Text(sender)
                    .font(.notch(size: 10, weight: .semibold))
                    .foregroundStyle(Color.white.level(0.5))
            }
            Text(message.text)
                .font(.notch(size: 12))
                .foregroundStyle(.white)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(
                    RoundedRectangle(cornerRadius: Theme.Radius.medium, style: .continuous)
                        .fill(message.isMine ? Theme.blue.opacity(0.45) : Color.white.level(0.12))
                )
                .textSelection(.enabled)
        }
        .frame(maxWidth: .infinity, alignment: message.isMine ? .trailing : .leading)
    }
}

/// Enter sends the text into the chat in Teams (spec MT-4).
private struct TeamsReplyField: View {
    var teams: TeamsService
    let chat: TeamsChat
    let sent: () -> Void

    @State private var text = ""
    @State private var isSending = false
    @State private var failed = false
    @FocusState private var isFocused: Bool
    @Environment(\.holdForReply) private var holdForReply
    @Environment(\.takeKeyboard) private var takeKeyboard

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 8) {
                TextField("Reply to \(chat.name)…", text: $text)
                    .textFieldStyle(.plain)
                    .font(.notch(size: 13))
                    .padding(.horizontal, 10)
                    .frame(height: 30)
                    .background(RoundedRectangle(cornerRadius: Theme.Radius.medium, style: .continuous).fill(Color.white.level(0.1)))
                    .focused($isFocused)
                    .onSubmit(send)
                    .disabled(isSending)
                    .onChange(of: isFocused) { _, focused in if focused { holdForReply() } }
                    .simultaneousGesture(TapGesture().onEnded { takeKeyboard() })
                Button(action: send) {
                    Group {
                        if isSending { ProgressView().controlSize(.small) } else { Image(systemName: "paperplane.fill") }
                    }
                    .font(.notch(size: 12, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 30, height: 30)
                    .background(RoundedRectangle(cornerRadius: Theme.Radius.medium, style: .continuous).fill(Theme.blue))
                }
                .buttonStyle(.notch)
                .notchHover(.rounded(Theme.Radius.medium))
                .disabled(text.trimmingCharacters(in: .whitespaces).isEmpty || isSending)
            }
            if failed {
                Text("Not sent: Teams didn't show it. Your text is kept.")
                    .font(.notch(size: 10))
                    .foregroundStyle(Theme.red)
            }
        }
    }

    private func send() {
        let reply = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !reply.isEmpty, !isSending else { return }
        isSending = true
        failed = false
        Task {
            let done = await teams.send(reply, to: chat.id)
            isSending = false
            if done {
                text = ""
                sent()
            } else {
                failed = true
            }
        }
    }
}
