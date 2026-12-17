import Foundation

/// What each module does, in two or three sentences, for the tour's Choose your modules step
/// (spec OB-33). A new `FeatureID` needs its text here; a test checks every listed module.
enum OnboardingModuleTexts {
    static func text(for feature: FeatureID) -> String {
        texts[feature] ?? ""
    }

    private static let texts: [FeatureID: String] = [
        .calendar: "Today's events and the days ahead, with a strip to jump between days; block time with +. "
            + "Meetings get a Join button and a countdown beside the closed notch before they start.",
        .myDay: "Your day at a glance: today's meetings, what is due today and the weather, side by side. "
            + "It drops down by itself at the first unlock of the day, even when switched off here.",
        .weather: "Now, the next 24 hours and 7 days, as a tab of the Calendar. "
            + "Use your current location or a saved place.",
        .notifications: "Your messages and alerts in one place, grouped by app, also from Beeper, Google Chat, Teams and Mail. "
            + "New ones drop down under the notch, and you can reply or dismiss them right there.",
        .reminders: "Your Apple Reminders as a quick to-do list. "
            + "Add one with New task at the top of a list; times like “tomorrow 9” set the due date. "
            + "Overdue tasks wait under the closed notch, and the counter turns orange an hour before one is due.",
        .notes: "Apple Notes in the notch, with formatting, to-do lists and your favorites on top: right-click a note to add it. "
            + "A click on a title folds that part of the list. "
            + "Jot something down without switching apps; ⇧⌘L turns lines into checkboxes, in Apple Notes too. "
            + "Opened during a meeting, it starts a note named after it.",
        .calculator: "A calculator that is always one hover away. "
            + "Copy a number anywhere and the notch opens here with it, ready to work with.",
        .clipboard: "A history of everything you copy, text and images, kept across restarts. "
            + "Click an item to paste it back into the app you are in.",
        .tray: "A shelf for files: drop them on the notch to keep them at hand. "
            + "Drag them out again into any app or folder when you need them. "
            + "The enlarge button turns it into a small Finder for any folder.",
        .tools: "Timers, a stopwatch with laps and a pomodoro. Quick toggles like Keep Awake sit behind the switch "
            + "button at the top right, next to the top-row buttons as tiles. "
            + "Running timers stay beside the closed notch, with controls on hover.",
        .appleShortcuts: "Your Shortcuts from the Shortcuts app as tiles: click one to run it. "
            + "Search by typing, pin favourites to the top, and + makes a new one in the Shortcuts app.",
        .terminal: "A real shell inside the notch, with tabs, a split view and your saved commands. "
            + "A long command tells you beside the notch when it is done, and the AI can explain a failure.",
        .claudeChat: "Ask Claude, ChatGPT, Gemini or Apple's on-device model without leaving the app you are in. "
            + "The Usage tab shows how much of your Claude limits is left and when they reset.",
        .claudeSessions: "Every Claude Code session in Terminal, VS Code or the Claude app, with what it is doing now. "
            + "A tab of the AI module; click a session to jump to its window.",
        .claudeUsage: "Your Claude, ChatGPT and Gemini usage and when the limits reset, at a glance. "
            + "It lives as the Usage tab of the AI module, and a pill beside the notch warns when you run low. "
            + "Add a second account, like the desktop app's, in Settings › General.",
        .stats: "CPU, memory, disk and network of your Mac at a glance; Clean on the Disk card frees space. "
            + "The Batteries tab shows your connected devices and their charge.",
        .battery: "Batteries of your Mac, AirPods, mouse and other connected devices. "
            + "It lives as a tab of System, and warns beside the notch when one runs low.",
        .screenTime: "What macOS's Screen Time recorded on this Mac: apps, websites, categories, pickups and notifications. "
            + "It lives as a tab of System; pick today, yesterday or the last 7 days.",
        .search: "One field that finds apps, settings, files, copied texts, notes, reminders, events and more. "
            + "Give it a shortcut in Settings › Modules, type, and open the best hit with Enter.",
        .music: "Play, pause and skip what any player plays, with the cover and the track. "
            + "Point at the cover at the closed notch's left end for the player, swipe sideways on it to change the track; "
            + "the Mixer sets each app's own volume.",
        .home: "Tiles with what matters from your modules: the next event, the clock, CPU and more. "
            + "Click a tile to open its module, drag it to move it; right-click the Home › Add Tiles to add more and resize them. "
            + "Some tiles work on their own, like the Notepad calculator."
    ]
}
