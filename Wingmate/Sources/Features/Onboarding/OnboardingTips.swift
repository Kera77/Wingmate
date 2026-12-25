import Foundation

/// The first-use tip of every module and of every tab, in one place (spec OB-27, OB-29, OB-37):
/// two or three short sentences touching each function. A new `FeatureID` or tab needs its tip
/// here; a test checks that every module and tab has one.
enum OnboardingTips {
    static let resizeID = "resize"
    static let resizeText = "Drag the bottom-right corner to resize a module. The size is kept for next time."

    /// The tabs that get a tip of their own (spec OB-37).
    static let tabs: [FeatureID: [String]] = [
        .notifications: ["all", "chats", "beeper", "network", "googleChat", "teams", "mail"],
        .tools: ToolsTab.allCases.map(\.rawValue),
        .clipboard: ClipboardTab.allCases.map(\.rawValue),
        .tray: ["tray", "screenshots", "folder"]
    ]

    /// A tip's id: the module's, or the module's and its tab's for modules with tabs.
    static func id(for feature: FeatureID, tab: String?) -> String {
        guard tabs[feature] != nil, let tab else { return feature.rawValue }
        return "\(feature.rawValue).\(tab)"
    }

    static func text(forID id: String) -> String {
        texts[id] ?? ""
    }

    /// The notifications tab a tip belongs to; every highlighted network shares one.
    static func tab(_ tab: NotificationsTab) -> String {
        if case .network = tab { return "network" }
        return tab.rawValue
    }

    /// The tray tab a tip belongs to: the tray, the screenshots or an added folder.
    @MainActor static func trayTab(_ folder: UUID?) -> String {
        guard let folder else { return "tray" }
        return folder == TrayStore.screenshotsID ? "screenshots" : "folder"
    }

    private static let texts: [String: String] = [
        "home": "Click a tile (or spread two fingers over it) to open its module; pinch to come back (or swipe down, "
            + "Settings › Modules › Home › Back to Home). Drag a tile to move it. Right-click the Home › Add Tiles; "
            + "in Arrange Home drag a tile's corner to resize it. "
            + "On the Notepad tile you type calculations as in the Calculator.",
        "calendar": "Click a day in the strip or swipe over it to see that day; Join opens the meeting link. "
            + "The icon beside the Calendar and Weather tabs (or at the strip's end) opens the month view. "
            + "Click + or drag over the timeline to block time. "
            + "Before a meeting a countdown waits beside the "
            + "closed notch; hover it for the name and Join, or swipe up to hide it, then the next.",
        "weather": "Now, the next 24 hours and the next 7 days. Choose your current location or saved places in "
            + "Settings › Calendar › Weather.",
        "myDay": "Meetings, what is due today and the weather, side by side; click a column's title to open its module. "
            + "It drops down at the first unlock of the day and stays until you swipe up; set it in Settings › Calendar › Weather.",
        "notifications.all": "Everything that arrived, grouped by app and sender; click one to open its app. "
            + "Swipe a notification up or click × to dismiss it, right-click to snooze it. Swipe over the tab row to "
            + "switch tabs. On a chat card under the notch, swipe down to type a reply.",
        "notifications.chats": "Your unread Beeper and Google Chat conversations as cards. Click a card to read it "
            + "and reply right here; the tick marks a Beeper chat as read.",
        "notifications.beeper": "Beeper's chats on the left, the conversation on the right; the sidebar button hides "
            + "the list. Hover a message to react or reply, drop a file to send it, and use the bell for a reminder.",
        "notifications.network": "The unread chats of a highlighted Beeper network, with a reply field on each card. "
            + "Choose which networks get their own tab and badge in Settings › Chats.",
        "notifications.googleChat": "Unread Google Chat messages, read from their notifications. Click a card to read "
            + "it and reply; it stays here until you read it in Google Chat. With the Google Chat Mac app the tab works "
            + "like Teams: conversations on the left, the chosen one and a reply field on the right; only a reply or the "
            + "tick marks one read.",
        "notifications.teams": "Your Teams chats from the Teams app or a browser window of its own, like Beeper: chats on "
            + "the left, @mentions first; the chosen chat and a reply field on the right. The sidebar button hides the "
            + "list, leaving the unread chats as cards; the tick marks one read. "
            + "During a meeting the mic and the controls sit beside the notch. "
            + "Teams in a background tab? Settings › Chats › Teams moves it to its own window.",
        "notifications.mail": "Unread mail from the inboxes of your Apple Mail accounts, grouped by account. Click a "
            + "message to open it in Gmail or Mail; pick the accounts in Settings › Chats.",
        "calculator": "Type a calculation on each line; the result shows on the right, click it to copy. Variables "
            + "(price = 1200), units (5 km in mi), currencies (10 eur to huf) and percentages work too; "
            + "lines in a row get their Σ on the empty "
            + "line below, and +20 goes on from the line above.",
        "notes": "Your Apple Notes: All iCloud on top lists every note, "
            + "or pick a folder and a note on the left, or write a draft and save it to Notes. "
            + "Edits save by themselves; ⌘B, ⌘I and the Aa menu format text, ⇧⌘L makes a checklist.",
        "reminders": "Click New task at the top of a list and type: “tomorrow 9” sets the date, or click the calendar "
            + "button beside it to pick a day and time. Click the "
            + "circle to complete a task, the i for its details; each column's header picks what it shows and its sort, "
            + "and Completed at its bottom reopens recent tasks. "
            + "An overdue task stays in a thin row under the closed notch until you complete it, dismiss it or click Later; "
            + "swipe it up to hide it for 30 minutes.",
        "claudeChat": "Ask Claude, ChatGPT, Gemini or Apple's on-device model; the header picks the provider, the model "
            + "(always the newest ones), the Claude account when you have several, and a template. Add the "
            + "clipboard, selected text or a file above the field. ⌃⌥A opens it from anywhere, Insert pastes an answer. "
            + "The i on the right of the header (also before the gear in the top row) asks Wingmate Help how anything in Wingmate works, "
            + "a second click goes back to a new chat; "
            + "Browse the guide searches the user guide without any AI.",
        "claudeUsage": "How much of your Claude, ChatGPT or Gemini limits is used and when they reset. Show at notch keeps "
            + "the open tab's AI beside the closed notch while you use it, Claude's chats too; "
            + "above 70% the AI in use shows there by itself. With a second account "
            + "(Settings › General › AI usage accounts) Auto shows the one in use, or pick one. Hover the pill's "
            + "session icons (one per running Claude Code session) to see them all, the current one opened; "
            + "a new session drops them down for a few seconds (flick up to hide). Sessions with a deploy come first; "
            + "a row's X, or a flick up on one session's drop-down, removes that session. "
            + "Both can be turned off in Settings › General › AI usage.",
        "claudeSessions": "Your Claude Code sessions, newest on top: Working, Asks, Finished, how long and what each is doing. "
            + "Click one to "
            + "bring its window forward, also from the AI pill's "
            + "drop-down (rest on one for its task, step and answer); "
            + "right-click to remove it. A running deploy shows a dot per step beside its count in the AI pill. "
            + "Needs Settings › General › Tell me when Claude Code asks.",
        "stats": "CPU, memory, network, disk and battery, with the busiest processes; click × twice to quit one. "
            + "Clean on the Disk card opens the Cleaner: leftovers of removed apps, caches, and removing an app "
            + "with its files (Open or Quit and the bin in its row: click once to grow, again to do it), "
            + "and files over 500 MB, all to the Trash. ‹ Stats (opened from the Disk card) or a pinch brings you back. "
            + "Drag the tiles to reorder them, right-click one to hide it; Options › Tiles brings them back. "
            + "Options picks what shows beside the closed notch and which warnings you get; "
            + "a warning's drop-down lists the five apps using the most, each with its own quit.",
        "battery": "Your Mac and connected devices with their charge; click one for its week and the time left. "
            + "A low device shows beside the notch; set the limit per device in Settings › General › Low battery.",
        "screenTime": "What macOS's Screen Time recorded on this Mac: pick today, yesterday or the last 7 days, and on the right "
            + "apps, websites, categories or notifications. It needs Full Disk Access and Screen Time turned on.",
        "search": "Type to find apps, settings, files, copied texts, notes, reminders, events, shortcuts and AI chats, "
            + "grouped by where they are. ↑ ↓ choose, Enter opens (a copied text is pasted). "
            + "Give it a shortcut in Settings › Modules › Search.",
        "music": "Controls any player: play, skip and drag the progress bar (shuffle, repeat and volume with Spotify). "
            + "The Mixer tab at the top sets each app's own volume and output. Swipe up on a new track's name to hide it.",
        "appleShortcuts": "Click a tile to run the shortcut; type to search and Return runs the first. Right-click "
            + "to edit it in Shortcuts, pin it to the top, hide it or add it to Tools. Text it hands back shows below with Copy, files go "
            + "to the Tray. + makes a new shortcut.",
        "terminal": "A real shell that keeps running when the notch closes. ⌘T opens a tab, ⌘D splits it, ⌘F finds, ⌘W closes. "
            + "The header has your saved commands (⚡), Claude Code in this folder, Copy output and, after a failure, Explain error.",
        "tools.timer": "Click a preset, or set the minutes with the arrows (or type them) and press Start or Return. "
            + "Up to five timers run at once beside the closed notch; hover one for Pause, +1 min and ×.",
        "tools.stopwatch": "Start, take laps while it runs, reset when stopped. The fastest lap is green, the slowest "
            + "red; Copy puts the laps on the clipboard. It also shows beside the closed notch, with controls on hover.",
        "tools.pomodoro": "Focus and breaks in turns: Start, Skip to the next phase, or × to stop it for good. The dots show the cycle, "
            + "below are today's sessions and the week. Lengths and Shortcuts to run are in Settings › Tools.",
        "clipboard.history": "Everything you copy, text and images; click an item to paste it, the star saves it. "
            + "⌥V pastes the last copy, hold it to choose one. Right-click a link › Clean Link drops its tracking parts. "
            + "Settings › Clipboard can add the page's link under copies made on chosen sites.",
        "clipboard.saved": "The items you starred stay here for good; drag to reorder them, "
            + "name them with the cursor icon, or add your own text. "
            + "⌥⇧V opens this list from any app.",
        "tray.tray": "Drop files on the closed notch to keep them here, or on AirDrop to send them. Drag them out into "
            + "any app (⌥ moves), press Space for Quick Look, click a tile to see its whole name. "
            + "While you drag one, Convert is on the left, AirDrop on the right and a bin at the bottom. "
            + "⌘-click several, then double-click one to open all, drag them together or press ⌫ to remove them (⌘Z undoes). "
            + "⌘C and ⌘V copy files; right-click to rename, convert, compress, share or open with another app. "
            + "The + adds a folder as its own tab; the enlarge button at the right browses any folder.",
        "tray.screenshots": "Your latest screenshots; open one to mark it up in the editor (Redact blurs e-mails and "
            + "numbers), or drag it into any app. The Text, QR Code, Color and Watch modes copy or watch what is on screen.",
        "tray.folder": "A folder you added with +, always up to date. Drag files in and out, press Space for Quick Look, "
            + "⌘-click several to open, drag or delete them together; ⌘Z brings deleted ones back. Right-click the tab for its colour."
    ]
}
