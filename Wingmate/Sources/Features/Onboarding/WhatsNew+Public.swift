import Foundation

/// The public releases' news, one section per module (spec WN-9, WN-10): everything the test
/// builds since the previous public release brought.
extension WhatsNew {
    /// 1.8.0: what 1.7.3…1.7.11 brought.
    static let publicSections: [WhatsNewSection] = [
        WhatsNewSection(title: "Home tiles", symbol: "square.grid.2x2", items: [
            WhatsNewItem(symbol: "square.grid.3x3", title: "New tiles",
                         text: "A Calculator that counts, a Notepad that calculates, Days with Join, "
                             + "a 1×2 or 2×2 Month and the weekly AI usage."),
            WhatsNewItem(symbol: "hand.draw", title: "Move them in the notch",
                         text: "Drag a tile to move it right in the notch; tiles take their module's colour."),
            WhatsNewItem(symbol: "calendar", title: "Calendar tile",
                         text: "It keeps its place in the grid and its events scroll; at the end the Home scrolls on.")
        ]),
        WhatsNewSection(title: "Gestures", symbol: "hand.pinch", items: [
            WhatsNewItem(symbol: "hand.pinch", title: "Spread to open",
                         text: "Spread two fingers over a badge, a drop-down or a tile to open it."),
            WhatsNewItem(symbol: "arrow.down.right.and.arrow.up.left", title: "Pinch to go back",
                         text: "Pinch to close what a task, badge or notification opened, or to get back to its drop-down."),
            WhatsNewItem(symbol: "hand.tap", title: "Calmer notch",
                         text: "One tap when a pinch opens the notch, and no focus change in the app behind it.")
        ]),
        WhatsNewSection(title: "Notifications", symbol: "bell.badge", items: [
            WhatsNewItem(symbol: "paintbrush", title: "In your design",
                         text: "Messages under the notch take your design, or stay plain black (Settings › Appearance)."),
            WhatsNewItem(symbol: "square.stack", title: "Two at once",
                         text: "A new notice no longer hides the one before: they stand one under the other."),
            WhatsNewItem(symbol: "applewatch", title: "Slim device notices",
                         text: "A connected watch, monitor or headphones shows as one slim row under the notch.")
        ]),
        WhatsNewSection(title: "Teams", symbol: "person.2.wave.2.fill", items: [
            WhatsNewItem(symbol: "bubble.left.and.text.bubble.right", title: "Teams in the notch",
                         text: "Keep the web Teams in a window of its own: unread chats, replies and a Teams (web) badge."),
            WhatsNewItem(symbol: "mic.slash.fill", title: "Teams meetings",
                         text: "Mic, camera, hand and Leave beside the notch, a mute shortcut, and a warning when you talk muted."),
            WhatsNewItem(symbol: "macwindow", title: "From any tab",
                         text: "Teams in a background tab can move to its own window.")
        ]),
        WhatsNewSection(title: "Spencer", symbol: "bell", items: [
            WhatsNewItem(symbol: "rectangle.3.group", title: "Layouts beside the notch",
                         text: "Spencer's bell restores a window layout; layouts for missing displays are greyed out."),
            WhatsNewItem(symbol: "display.2", title: "Switches by itself",
                         text: "Connect or remove a display and the right layout is offered, with 10 seconds to cancel."),
            WhatsNewItem(symbol: "arrow.counterclockwise", title: "Workspace actions",
                         text: "Restore Workspace and Update Workspace at the top of the menu, as in Spencer.")
        ]),
        WhatsNewSection(title: "Look", symbol: "paintpalette", items: [
            WhatsNewItem(symbol: "rectangle.tophalf.filled", title: "Black over glass",
                         text: "A new design: a black top row over the glass, parted by a sharp line."),
            WhatsNewItem(symbol: "slider.horizontal.3", title: "Menu bar colours",
                         text: "In a Center gradient, a slider sets where the middle colour stands.")
        ]),
        WhatsNewSection(title: "Calendar and tasks", symbol: "calendar", items: [
            WhatsNewItem(symbol: "calendar.day.timeline.left", title: "Today in the middle",
                         text: "The day strip centres today from the first opening, and swiping over the days works again."),
            WhatsNewItem(symbol: "checklist", title: "Tasks side by side",
                         text: "Both task lists line up, and every due date sits in a readable bubble.")
        ]),
        WhatsNewSection(title: "Chats and system", symbol: "bubble.left.and.bubble.right", items: [
            WhatsNewItem(symbol: "bubble.left.and.bubble.right", title: "Chats stay open",
                         text: "A Beeper card stays open after you answer; Google Chat groups show who wrote."),
            WhatsNewItem(symbol: "exclamationmark.triangle", title: "Who uses it all",
                         text: "A system warning beside the notch lists the five busiest apps, and you can quit them there.")
        ]),
        WhatsNewSection(title: "Settings and fixes", symbol: "gearshape", items: [
            WhatsNewItem(symbol: "testtube.2", title: "Beta updates",
                         text: "Settings › About: turn it on to get test builds before everyone else."),
            WhatsNewItem(symbol: "eye", title: "One click to hide",
                         text: "Settings › Modules: the eye beside a module shows or hides it; app searches start at the left."),
            WhatsNewItem(symbol: "phone", title: "Phone app fixed",
                         text: "The Phone app no longer gets stuck after a call.")
        ])
    ]

    /// 1.9.0: what 1.8.1…1.8.9 brought, and the new Cleaner icon.
    static let publicSections190: [WhatsNewSection] = [
        WhatsNewSection(title: "Claude Code", symbol: "terminal", items: [
            WhatsNewItem(symbol: "terminal", title: "Sessions at the usage ring",
                         text: "The AI ring's hover lists your Claude Code sessions from every app; click one to jump there."),
            WhatsNewItem(symbol: "text.line.first.and.arrowtriangle.forward", title: "What each one is doing",
                         text: "Each session shows its app's icon and its step, answer or task; rest on it for more."),
            WhatsNewItem(symbol: "hand.tap", title: "Answer from the notch",
                         text: "Claude's questions show their options as buttons, permissions get Allow and Deny.")
        ]),
        WhatsNewSection(title: "Cleaner", symbol: CleanerGlyph.symbol, items: [
            WhatsNewItem(symbol: CleanerGlyph.symbol, title: "A new Cleaner",
                         text: "Clean on the Stats' Disk card finds leftovers of removed apps, caches and large files."),
            WhatsNewItem(symbol: "trash", title: "Uninstall in one click",
                         text: "Two round buttons in an app's row: Open or Quit, and the bin that removes it with its files."),
            WhatsNewItem(symbol: "chart.bar.xaxis", title: "Disk bar",
                         text: "Largest part first, split into System, App data and Files, with Free at the end."),
            WhatsNewItem(symbol: "circle.circle", title: "Cleaning beside the notch",
                         text: "Close the notch while it cleans: a ring runs beside it and fills green when done.")
        ]),
        WhatsNewSection(title: "Tasks", symbol: "checklist", items: [
            WhatsNewItem(symbol: "exclamationmark.circle", title: "Overdue tasks stay",
                         text: "The oldest overdue task waits in a thin row under the notch; swipe it up to hide it for 30 minutes."),
            WhatsNewItem(symbol: "checklist", title: "Coloured counter",
                         text: "The counter turns orange an hour before a task is due and red once one is overdue."),
            WhatsNewItem(symbol: "calendar", title: "New date picker",
                         text: "Set a task's day and time right in the notch; its month shows whole.")
        ]),
        WhatsNewSection(title: "Notifications and chats", symbol: "bell.badge", items: [
            WhatsNewItem(symbol: "bell.badge", title: "Slimmer notifications",
                         text: "Notifications open only as wide as the notch when they fit; both notices have an X."),
            WhatsNewItem(symbol: "bubble.left.and.bubble.right", title: "Chat cards stay",
                         text: "Beeper and Google Chat cards stay open while you reply; Beeper chats open on the Chats tab.")
        ]),
        WhatsNewSection(title: "Look", symbol: "paintpalette", items: [
            WhatsNewItem(symbol: CleanerGlyph.symbol, title: "New Cleaner icon",
                         text: "The Cleaner's button is a drive with a small sparkle, filled like the others."),
            WhatsNewItem(symbol: "plus.magnifyingglass", title: "Growing buttons",
                         text: "The Cleaner's buttons grow a little under the pointer instead of turning grey.")
        ])
    ]

    /// 1.10.0: what 1.9.1…1.9.5 brought, above all the new name.
    static let publicSections1100: [WhatsNewSection] = [
        WhatsNewSection(title: "Wingmate", symbol: "sparkles", items: [
            WhatsNewItem(symbol: "sparkles", title: "Dynotch is now Wingmate",
                         text: "Same app, new name. Settings, accounts, chats and hooks came along."),
            WhatsNewItem(symbol: "hand.raised", title: "Permissions in one go",
                         text: "macOS asks for permissions once more; one window lists them, each with its button.")
        ]),
        WhatsNewSection(title: "Switcher and privacy", symbol: "rectangle.on.rectangle", items: [
            WhatsNewItem(symbol: "rectangle.on.rectangle", title: "Under the focused app",
                         text: "With Only covered windows, the switcher lists the windows under the app you work in."),
            WhatsNewItem(symbol: "lock.shield", title: "Logs without names",
                         text: "The logs leave out your user name and account names.")
        ])
    ]

    /// 1.11.0: what 1.10.1…1.10.12 brought.
    static let publicSections1110: [WhatsNewSection] = [
        WhatsNewSection(title: "New", symbol: "sparkles", items: [
            WhatsNewItem(symbol: "square.stack.3d.up.fill", title: "Shortcuts module",
                         text: "Your Shortcuts as tiles: click to run, type to search, + makes a new one in the Shortcuts app."),
            WhatsNewItem(symbol: "command", title: "Quick shortcuts",
                         text: "Settings › Modules › Quick shortcuts: tick modules and drag them into order; ⌃Space steps through them."),
            WhatsNewItem(symbol: "moon.fill", title: "Focus in the top row",
                         text: "Pick one of your Mac's Focuses and how long; its icon waits beside the notch, a click turns it off."),
            WhatsNewItem(symbol: "rectangle.and.hand.point.up.left", title: "Trackpad edge sliders",
                         text: "Slide along the edges for volume, brightness and keyboard light, in macOS or 1% steps.")
        ]),
        WhatsNewSection(title: "Under the notch", symbol: "text.below.photo", items: [
            WhatsNewItem(symbol: "text.below.photo", title: "What Claude and ChatGPT finished",
                         text: "Swipe down on a finished notice for its task and the start of its answer, also beside the notch."),
            WhatsNewItem(symbol: "hand.draw", title: "Swipes for pop-ups",
                         text: "Flick small notifications away with a swipe up; optionally open drop-downs with a swipe down."),
            WhatsNewItem(symbol: "cursorarrow.rays", title: "Pop-ups wait for you",
                         text: "A notification stays while the pointer is on it and goes 3 seconds after you move away."),
            WhatsNewItem(symbol: "rectangle.on.rectangle.slash", title: "Private while sharing",
                         text: "In a meeting share you still see the notch; the viewers see none of it.")
        ]),
        WhatsNewSection(title: "Smoother", symbol: "slider.horizontal.3", items: [
            WhatsNewItem(symbol: "arrow.counterclockwise", title: "Reset in the corner",
                         text: "The resize corner's reset button now sits inside the arc."),
            WhatsNewItem(symbol: "hand.point.up.left", title: "The module you left",
                         text: "A device notice opens the System module once; after that hover opens your last module again."),
            WhatsNewItem(symbol: "square.grid.2x2", title: "Scrolling rows",
                         text: "Swipe over the module icons and the buttons right of the notch when they don't all fit."),
            WhatsNewItem(symbol: "trash.fill", title: "Fixes",
                         text: "Empty Trash works, Spencer layouts for the connected displays, calmer Home tiles and tour.")
        ])
    ]

    /// 1.12.0: what 1.11.1 brought, and the Keep Awake changes after it.
    static let publicSections1120: [WhatsNewSection] = [
        WhatsNewSection(title: "Keep Awake", symbol: "cup.and.saucer.fill", items: [
            WhatsNewItem(symbol: "cup.and.saucer.fill", title: "Keep Awake in the top row",
                         text: "Click the cup and pick how long to keep the Mac awake: 30 min, 1 or 2 hours, "
                             + "Custom… or Indefinitely."),
            WhatsNewItem(symbol: "stop.fill", title: "Stop from beside the notch",
                         text: "The time left shows beside the closed notch; hover the cup and press Stop."),
            WhatsNewItem(symbol: "battery.25percent", title: "Keep Awake knows when to stop",
                         text: "It turns itself off when its time is up or below 20% battery, and tells you.")
        ])
    ]

    static let publicSections1130: [WhatsNewSection] = [
        WhatsNewSection(title: "Notch", symbol: "rectangle.topthird.inset.filled", items: [
            WhatsNewItem(symbol: "switch.2", title: "Every top-row button as a toggle",
                         text: "Focus follows mouse, keyboard lock, pin, iPad, Spencer, Cleaner, Focus and Settings are tiles too."),
            WhatsNewItem(symbol: "cursorarrow.rays", title: "Hover on the module icons",
                         text: "The module icons left of the notch light up under the pointer, like the buttons on the right."),
            WhatsNewItem(symbol: "chevron.up", title: "One swipe up puts it away",
                         text: "An opened \"Claude finished\" notice goes away with a single swipe up.")
        ]),
        WhatsNewSection(title: "AI", symbol: "sparkles", items: [
            WhatsNewItem(symbol: "text.cursor", title: "Clear prompt field",
                         text: "\"Here comes the prompt\" stays until you type, without the blue frame."),
            WhatsNewItem(symbol: "keyboard", title: "Quick reopen fixed",
                         text: "Opening the AI again right after closing it by its shortcut no longer greys the module out.")
        ])
    ]

    static let publicSections1140: [WhatsNewSection] = [
        WhatsNewSection(title: "Wingmate Help", symbol: "info.circle", items: [
            WhatsNewItem(symbol: "info.circle", title: "Ask how Wingmate works",
                         text: "The i in the AI header and before the gear answers with your own Claude or ChatGPT."),
            WhatsNewItem(symbol: "book", title: "Help without AI",
                         text: "Browse the guide searches the user guide on your Mac; nothing is sent anywhere."),
            WhatsNewItem(symbol: "arrow.left", title: "Unfolds when you point",
                         text: "Point at the i to see what it does; click it again to go back to a new chat.")
        ]),
        WhatsNewSection(title: "Claude finished", symbol: "checkmark.circle", items: [
            WhatsNewItem(symbol: "checkmark.circle", title: "Tidies itself",
                         text: "It goes when you type into that session again."),
            WhatsNewItem(symbol: "text.bubble", title: "Session and answer",
                         text: "Swiped down it shows the session's name and the answer, unfolding under the notch.")
        ]),
        WhatsNewSection(title: "Backup and Keep Awake", symbol: "square.and.arrow.up.on.square", items: [
            WhatsNewItem(symbol: "square.and.arrow.up.on.square", title: "Export and import settings",
                         text: "Settings › General › Backup saves your settings to a file and brings them back, also on another Mac."),
            WhatsNewItem(symbol: "arrow.clockwise", title: "Restart Keep Awake",
                         text: "Hover the cup beside the notch: Restart starts the same length over, Stop turns it off.")
        ]),
        WhatsNewSection(title: "Calendar", symbol: "calendar", items: [
            WhatsNewItem(symbol: "calendar", title: "Today in the middle",
                         text: "Coming back to the Calendar puts today in the middle, and the days beside it step down in size."),
            WhatsNewItem(symbol: "video", title: "Calmer Join",
                         text: "The Join button is a darker, calmer green.")
        ]),
        WhatsNewSection(title: "Smoother", symbol: "slider.horizontal.3", items: [
            WhatsNewItem(symbol: "rectangle.2.swap", title: "Calmer module jumps",
                         text: "Jumping to a module further away fades straight to it, without the old one sliding past."),
            WhatsNewItem(symbol: "capsule", title: "Tabs that move alike",
                         text: "Every row of tabs now changes its content like the Notifications' tabs."),
            WhatsNewItem(symbol: "cursorarrow.rays", title: "Hover in the button's shape",
                         text: "Pointing at a button highlights its own shape, and the module icons no longer touch the selected one.")
        ]),
        WhatsNewSection(title: "Quicker", symbol: "bolt", items: [
            WhatsNewItem(symbol: "rectangle.stack", title: "Instant window switcher",
                         text: "A quick swipe switches at once, even after the Mac sat idle for a while."),
            WhatsNewItem(symbol: "chevron.down", title: "Snappier drop-downs",
                         text: "The lists beside the notch drop down as quickly as the badges' lists, shadow and all."),
            WhatsNewItem(symbol: "hand.point.up.left", title: "Taps only from the trackpad",
                         text: "The trackpad taps only for what you did on it, not for a mouse or a Magic Mouse.")
        ]),
        WhatsNewSection(title: "Notch", symbol: "rectangle.topthird.inset.filled", items: [
            WhatsNewItem(symbol: "capsule", title: "Pill fixes",
                         text: "With the Pill style, the ⌃Space bar shows all its buttons and the AI usage ring stays inside."),
            WhatsNewItem(symbol: "macwindow", title: "No grey module on quick reopen",
                         text: "Opening and closing the notch quickly always shows the module's content."),
            WhatsNewItem(symbol: "rectangle.righthalf.inset.filled", title: "Steady top row",
                         text: "Switching to a smaller module no longer leaves a gap among the buttons beside the notch.")
        ])
    ]

    /// 1.15.0: what 1.14.1…1.14.5 brought, with the fixes made for it.
    static let publicSections1150: [WhatsNewSection] = [
        WhatsNewSection(title: "Calculator", symbol: "sum", items: [
            WhatsNewItem(symbol: "sum", title: "Sums by itself",
                         text: "Lines in a row get their sum on the empty line below; +20 goes on from the line above, ans reuses it."),
            WhatsNewItem(symbol: "eye", title: "Results on glass",
                         text: "With the glass designs the results and sums are lighter, so they stand out.")
        ]),
        WhatsNewSection(title: "Screenshots", symbol: "camera.viewfinder", items: [
            WhatsNewItem(symbol: "eye.slash", title: "Blur and Redact",
                         text: "Blur hides anything for good; Redact finds e-mails, phone and card numbers on the shot and blurs them."),
            WhatsNewItem(symbol: "plus.magnifyingglass", title: "Magnifier and any colour",
                         text: "A round loupe enlarges a detail; More Colours… picks any colour and the last five stay at hand."),
            WhatsNewItem(symbol: "macwindow", title: "Editor in a window",
                         text: "Settings › Screenshots opens the editor in a macOS-style window you move to any display."),
            WhatsNewItem(symbol: "arrow.uturn.backward", title: "Click to edit, ⌘Z to undo",
                         text: "Click or swipe down the new shot to edit it; undo works for every change, a crop too.")
        ]),
        WhatsNewSection(title: "Appearance", symbol: "paintpalette", items: [
            WhatsNewItem(symbol: "paintpalette", title: "Your own accent colour",
                         text: "Settings › Appearance › Accent colour: pick one or type its hex; light ones are dimmed in the glass."),
            WhatsNewItem(symbol: "video.fill", title: "Calmer buttons",
                         text: "Every Join is the same blue button; Start and Answer share one natural green."),
            WhatsNewItem(symbol: "rectangle.split.3x1", title: "Design picker fits",
                         text: "All four designs fit in the Design picker, Black too.")
        ]),
        WhatsNewSection(title: "AI and sessions", symbol: "sparkles", items: [
            WhatsNewItem(symbol: "info.circle", title: "Help takes you there",
                         text: "Help answers get Open buttons to the setting or module; a Wingmate Help chip brings you back."),
            WhatsNewItem(symbol: "terminal", title: "Session names",
                         text: "The Sessions tab shows the name each Claude Code session got."),
            WhatsNewItem(symbol: "gauge.with.needle", title: "Weekly limit on hover",
                         text: "Hovering the session ring beside the notch shows your weekly limit too."),
            WhatsNewItem(symbol: "exclamationmark.triangle", title: "A warning you can see",
                         text: "Above 90% the usage shows in red on a dark capsule, readable with any accent colour.")
        ]),
        WhatsNewSection(title: "Notch", symbol: "rectangle.topthird.inset.filled", items: [
            WhatsNewItem(symbol: "menubar.rectangle", title: "Menu bar stays clear",
                         text: "If something beside the notch would cover the menu bar, a short white line stands there; hover it."),
            WhatsNewItem(symbol: "hand.draw", title: "Swipes at once",
                         text: "The window switcher reacts at once to the first swipe, even after a long break."),
            WhatsNewItem(symbol: "info.circle", title: "Task details in the notch",
                         text: "A task's i opens its details in the notch, only as large as they need."),
            WhatsNewItem(symbol: "bell", title: "Swipe down the lower notification",
                         text: "With two notifications under the notch, the lower one opens with a swipe down too.")
        ])
    ]

    /// 1.16.0: what 1.15.1 brought, with the hover polish made for it.
    static let publicSections1160: [WhatsNewSection] = [
        WhatsNewSection(title: "Clipboard and Notes", symbol: "doc.on.clipboard", items: [
            WhatsNewItem(symbol: "character.cursor.ibeam", title: "Name your saved clips",
                         text: "Clipboard › Saved: give an item a name; it shows small above it and search finds it."),
            WhatsNewItem(symbol: "note.text", title: "All iCloud in Notes",
                         text: "All your notes in one list, always on top, like in Apple Notes.")
        ]),
        WhatsNewSection(title: "Chats", symbol: "bubble.left.and.bubble.right", items: [
            WhatsNewItem(symbol: "arrowshape.turn.up.left", title: "Calmer Beeper",
                         text: "Plain chat icons, a faint emoji strip, and Reply and React light up under the mouse."),
            WhatsNewItem(symbol: "text.bubble", title: "Thread names",
                         text: "A followed Google Chat thread's notification shows its chat's or group's name.")
        ]),
        WhatsNewSection(title: "Tray and timers", symbol: "tray", items: [
            WhatsNewItem(symbol: "doc", title: "Lighter tray hover",
                         text: "A hovered file just grows a little, and its full name sits on a soft frosted card."),
            WhatsNewItem(symbol: "xmark.circle", title: "Stop the pomodoro",
                         text: "An × on the pomodoro and in its controls beside the notch stops it for good.")
        ]),
        WhatsNewSection(title: "Appearance", symbol: "paintpalette", items: [
            WhatsNewItem(symbol: "paintbrush", title: "Cleaner details",
                         text: "Design picker from edge to edge, red AI warning without a frame, full calendar in the tab row.")
        ])
    ]

    /// 1.19.0: what the test builds 1.18.1…1.18.3 brought.
    static let publicSections1190: [WhatsNewSection] = [
        WhatsNewSection(title: "AI usage", symbol: "gauge.with.dots.needle.50percent", items: [
            WhatsNewItem(symbol: "gauge.with.dots.needle.50percent", title: "Usage of the AI you use",
                         text: "The ring beside the notch follows Claude or ChatGPT, whichever is working; both show as two rings."),
            WhatsNewItem(symbol: "pin", title: "Pin each AI",
                         text: "Show at notch pins the AI whose tab is open, Claude and ChatGPT each on their own."),
            WhatsNewItem(symbol: "questionmark.bubble", title: "Two apps asking",
                         text: "Questions from the Claude app and VS Code stay under the notch together.")
        ]),
        WhatsNewSection(title: "Notch and shortcuts", symbol: "keyboard", items: [
            WhatsNewItem(symbol: "arrowshape.turn.up.left", title: "Reply with a swipe down",
                         text: "On a chat card opened by hover, swipe down and type: the reply field takes it."),
            WhatsNewItem(symbol: "keyboard", title: "Instant Quick shortcuts",
                         text: "A quick press opens the module the moment you let go of the keys."),
            WhatsNewItem(symbol: "lock.open", title: "Pin goes with its module",
                         text: "A module that pinned the notch lets go when you move to another module."),
            WhatsNewItem(symbol: "macwindow.on.rectangle", title: "Overlapping windows",
                         text: "Focus follows mouse no longer types into a window half hidden behind the one in front.")
        ]),
        WhatsNewSection(title: "Tray, Notes and Beeper", symbol: "tray.and.arrow.up", items: [
            WhatsNewItem(symbol: "tray.and.arrow.up", title: "Drag from the Tray anywhere",
                         text: "Drop a tray file into a browser or Gmail to attach it, not only into Finder."),
            WhatsNewItem(symbol: "wingmate.notes", title: "New Notes icon and Beeper logos",
                         text: "Notes looks like Apple's Notes icon in white; Beeper shows the real network logos."),
            WhatsNewItem(symbol: "text.rectangle", title: "Cleaner modules",
                         text: "The Tray hover has no grey box, and the Info module is gone; the version stays in Settings › About.")
        ])
    ]

    /// 1.18.0: smooth task ticks, memory first, readable badge lists, the Claude app always asks under the notch.
    static let publicSections1180: [WhatsNewSection] = [
        WhatsNewSection(title: "Claude", symbol: "questionmark.bubble", items: [
            WhatsNewItem(symbol: "hand.raised", title: "Claude app needs you",
                         text: "When the Claude app asks for approval or an answer, it always shows under the notch until you go to it.")
        ]),
        WhatsNewSection(title: "Tasks and stats", symbol: "checklist", items: [
            WhatsNewItem(symbol: "checkmark.circle", title: "Smooth ticks",
                         text: "A ticked task fades once, and the list closes or moves to your other tasks without jumping."),
            WhatsNewItem(symbol: "memorychip", title: "Memory first",
                         text: "Top processes are sorted by memory by default; CPU is one click away.")
        ]),
        WhatsNewSection(title: "Appearance", symbol: "paintpalette", items: [
            WhatsNewItem(symbol: "app.badge", title: "Readable badge lists",
                         text: "A badge's list under the notch keeps full glass in Liquid glass, so its text stays readable.")
        ])
    ]

    /// 1.17.0: what 1.16.1 brought, with Claude Code's sign-in renewed by Wingmate.
    static let publicSections1170: [WhatsNewSection] = [
        WhatsNewSection(title: "AI usage", symbol: "gauge.with.dots.needle.67percent", items: [
            WhatsNewItem(symbol: "key", title: "No more expired token",
                         text: "Wingmate renews Claude Code's sign-in by itself, so your usage shows even after days without Claude Code.")
        ]),
        WhatsNewSection(title: "Notch and displays", symbol: "app.badge", items: [
            WhatsNewItem(symbol: "app.badge", title: "Badges nearest the notch stay",
                         text: "When badges do not fit, the left icons step aside first, then the far-left badges go behind the +."),
            WhatsNewItem(symbol: "bell", title: "Spencer after login",
                         text: "A minute after you log in, the layout for your displays is set; the MacBook alone is recognised too.")
        ])
    ]
}
