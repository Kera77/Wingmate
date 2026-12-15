import Foundation
import Testing
@testable import Wingmate

/// Reading the web Teams (spec MT-1…MT-6).
struct TeamsTests {
    @Test func domIDsMarkTheChatListAndTheMessages() {
        #expect(TeamsPage.part(ofDOM: "title-chat-list-item_19:abc@thread.v2") == .title("19:abc@thread.v2"))
        #expect(TeamsPage.part(ofDOM: "message-preview-chat-list-item_48:notes") == .preview("48:notes"))
        #expect(TeamsPage.part(ofDOM: "time-chat-list-item_48:notes") == .time("48:notes"))
        #expect(TeamsPage.part(ofDOM: "chat-header-19:abc@thread.v2") == .header("19:abc@thread.v2"))
        #expect(TeamsPage.part(ofDOM: "chat-header-find-in-chat-search") == nil)
        #expect(TeamsPage.part(ofDOM: "author-1795698837291") == .author("1795698837291"))
        #expect(TeamsPage.part(ofDOM: "message-body-1795698837291") == .body("1795698837291"))
        #expect(TeamsPage.part(ofDOM: "content-1795698837291") == .content("1795698837291"))
        #expect(TeamsPage.part(ofDOM: "content-abc") == nil)
    }

    @Test func windowsAndHosts() {
        #expect(TeamsPage.isTeamsWindow(title: "Loginet2 — teams.live.com"))
        #expect(TeamsPage.isTeamsWindow(title: "Chat | Anna | Microsoft Teams"))
        #expect(!TeamsPage.isTeamsWindow(title: "Loginet2 — chat.google.com"))
        #expect(TeamsPage.isTeamsWindow(title: "Loginet — Teams & 78 Tabs"))
        #expect(TeamsPage.isTeamsWindow(title: "Loginet — (3) Teams"))
        #expect(!TeamsPage.isTeamsWindow(title: "Loginet — Teams of the NBA & 78 Tabs"))
        #expect(!TeamsPage.isTeamsWindow(title: "Loginet — Inbox & 78 Tabs"))
        #expect(TeamsPage.isTeamsHost("teams.live.com"))
        #expect(TeamsPage.isTeamsHost("teams.cloud.microsoft"))
        #expect(!TeamsPage.isTeamsHost("live.com"))
    }

    @Test func unreadAndMentionsComeFromTheRowLabel() {
        let label = "Unread message One on one chat Anna Hello 10:24"
        #expect(TeamsPage.isUnread(label: label))
        #expect(!TeamsPage.isUnread(label: "One on one chat Anna Hello 10:24"))
        #expect(TeamsPage.isMention(label: "Personal at mention Unread message Group"))
        var snapshot = TeamsSnapshot()
        snapshot.chats = [
            TeamsChat(id: "a", name: "A", isUnread: true),
            TeamsChat(id: "b", name: "B"),
            TeamsChat(id: "c", name: "C", isUnread: true, isMention: true)
        ]
        #expect(snapshot.unread.map(\.id) == ["c", "a"])
    }

    @Test func meetingControls() {
        #expect(TeamsPage.control(domID: "hangup-button", label: "Leave") == .leave)
        #expect(TeamsPage.control(domID: "", label: "Unmute (⌘+Shift+M)") == .mic)
        #expect(TeamsPage.control(domID: "", label: "Turn camera on") == .camera)
        #expect(TeamsPage.control(domID: "", label: "Video call") == nil)
        #expect(TeamsPage.control(domID: "", label: "Raise") == .hand)
        #expect(TeamsPage.control(domID: "", label: "Send") == nil)
        #expect(TeamsPage.isMuted(label: "Unmute (⌘+Shift+M)", toggleValue: nil) == true)
        #expect(TeamsPage.isMuted(label: "Mute (⌘+Shift+M)", toggleValue: nil) == false)
        #expect(TeamsPage.isMuted(label: "Mic", toggleValue: 1) == false)
        #expect(TeamsPage.isCameraOn(label: "Turn camera off", toggleValue: nil) == true)
        #expect(TeamsPage.meetingTitle(fromPageTitle: "Weekly sync | Microsoft Teams") == "Weekly sync")
        #expect(TeamsPage.meetingTitle(fromPageTitle: "Microsoft Teams") == "Teams meeting")
    }

    @MainActor @Test func theMeetingSitsBesideTheNotch() {
        let meeting = TeamsMeeting(title: "Sync", isMuted: true, controls: [.mic, .leave])
        let items = IndicatorItem.items(meetings: [], usage: nil, teams: (meeting, Date()))
        #expect(items.map(\.id) == ["teams"])
        #expect(items[0].slotWidth > 0)
        #expect(NotchController.pinchFeature(of: items[0]) == .notifications)
        #expect(NotificationsTab.shown(mail: false, teams: true).contains(.teams))
        #expect(!NotificationsTab.shown(mail: false).contains(.teams))
    }

    /// Spec MT-16: @mentions first, then the unread chats, then the rest, in the page's order, at most 30.
    @Test func theChatListPutsMentionsAndUnreadFirst() {
        let chats = [
            TeamsChat(id: "a", name: "A"),
            TeamsChat(id: "b", name: "B", isUnread: true),
            TeamsChat(id: "c", name: "C", isUnread: true, isMention: true),
            TeamsChat(id: "d", name: "D", isUnread: true)
        ]
        #expect(ChatColumns.ordered(chats).map(\.id) == ["c", "b", "d", "a"])
        let many = (0..<40).map { TeamsChat(id: "\($0)", name: "\($0)") }
        #expect(ChatColumns.ordered(many).count == 30)
        let app = BadgeApp(bundleID: TeamsWebReader.appID, name: "Microsoft Teams", isEnabled: true, icon: .app)
        #expect(BadgeApp.chatTab(for: app) == .teams)
    }

    @Test func unreadChatsPutMentionsFirst() {
        let chats = [
            TeamsChat(id: "a", name: "A", isUnread: true), TeamsChat(id: "b", name: "B"),
            TeamsChat(id: "c", name: "C", isUnread: true, isMention: true)
        ]
        #expect(ChatColumns.unread(chats).map(\.id) == ["c", "a"])
    }

    @Test func googleChatConversationsBecomeListRows() {
        var conversation = ChatWebConversation(id: "dm/x", name: "Anna", isUnread: true, unreadCount: 2)
        #expect(GoogleChatWebService.columnChat(conversation).preview.isEmpty)
        conversation.preview = ChatWebPreview(name: "Anna", time: "12:30", sender: nil, text: "Szia")
        let row = GoogleChatWebService.columnChat(conversation)
        #expect(row.preview == "Szia" && row.time == "12:30" && row.isUnread && row.id == "dm/x")
    }

    /// Spec MT-24, MT-25: Teams' chat list folded, its page has no chats.
    @MainActor @Test func unreadWithoutTheChatList() {
        #expect(TeamsPage.unread(inNavigation: "Chat") == nil)
        #expect(TeamsPage.unread(inNavigation: "Chat, 2 unread") == 2)
        #expect(TeamsPage.unread(inNavigation: "Chat unread") == 1)
        #expect(TeamsPage.unread(inNavigation: "Activity, 3 unread") == nil)
        #expect(TeamsPage.isUnfoldButton(label: "Select or drag to expand"))
        let seen = Date(timeIntervalSince1970: 100)
        let note = { (id: Int64, app: String, title: String, time: TimeInterval) in
            AppNotification(
                id: id, appIdentifier: app, title: title, subtitle: "", body: "", date: Date(timeIntervalSince1970: time),
                site: app == "com.apple.ical" ? "teams.microsoft.com" : nil
            )
        }
        let all = [
            note(1, "com.microsoft.teams2", "Anna", 200), note(2, "com.microsoft.teams2", "Anna", 201),
            note(3, "com.microsoft.teams2", "Team", 202), note(4, "com.microsoft.teams2", "Read", 50),
            note(5, "com.apple.ical", "Sync", 203)
        ]
        #expect(TeamsService.unreadChats(all, since: seen) == 2)
        #expect(NotificationApp.isDefaultEnabled(identifier: "com.microsoft.teams2", name: "Microsoft Teams"))
    }
}
