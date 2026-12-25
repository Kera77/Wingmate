# Changelog

## [Unreleased]

## [1.81.0] - 2026-12-25

Public release: flick away one thing after another at the closed notch.

### Fixed

- Notch: several things can be flicked away one after another without leaving the notch. After a meeting's countdown the next one opens in its place (or the sessions, if they slid there), and a notch that opens with a swipe down no longer opens by itself after a notice beside it was flicked away. The help and the calendar's tip say so (K-43).

## [1.80.0] - 2026-12-25

Public release: nothing personal in logs, the network cache or the settings file.

### Changed

- The tour names Automations, window snapping, the trackpad edge sliders, the keyboard lock and the iPad display; Full setup has the Automations page (OB-45).
- Settings › Permissions lists Microphone and Location, and everything Full Disk Access is used for (C-13).
- Export Settings leaves out the chosen mail accounts, the weather's place, and the Terminal's saved commands and tabs; an import keeps the ones on the Mac (BI-9).
- The Google Chat app is installed only when it is signed with Wingmate's own certificate (GW-48).

### Fixed

- Export Settings could hold the text of a note whose saving was interrupted; it never does now. Lists that name your apps, sites, calendars, places and automations go in only with "Include notes and personal lists", off by default (BI-10).
- The call log wrote whole button labels, which could be window titles with names and e-mail addresses, and Copy Diagnostics could include them. Only their shape is logged now, the old log is deleted, and e-mail addresses are left out of the report (P-12, C-13).
- Network replies are kept in memory only: the system's cache wrote the app's requests to disk, with the Beeper and Claude sign-in tokens and chats. The stored cache is deleted at launch (C-14).
- Every log line is cleaned before it is written: no e-mail address, link path, user name or file name quoted by an error; older logs are cleaned at launch (C-15).
- The battery tip and the guide point to Settings › General for the low battery limits; the tour no longer names a removed setting.

## [1.79.0] - 2026-12-24

Public release: Wingmate fits MacBooks without a notch too.

### Fixed

- Macs without a notch (for example an M1 MacBook Air): everything beside the closed notch fits their thinner menu bar, as a drawn notch and as a pill; the battery ring and, in a pill, the AI usage, countdown and song capsules were cut off. The mixer under the volume display opens right below the notch. Macs with a notch are unchanged (D-79).

### Development

- The Dev window can stand in for a MacBook without a notch: Display › MacBook Without a Notch, ⌥⌘M (U-36).

## [1.78.0] - 2026-12-24

Public release: the Tray works with several files at once, and does more of what the Finder does.

### Added

- Tray: double-click one of several picked files to open them all, also with ⌘O or right-click › Open N Items. Zips are unzipped one after the other, folders are left out, more than 10 items ask first (FT-65).
- Tray: dragging a picked file takes all the picked ones, into other apps and onto Convert, AirDrop and the bin (FT-66).
- Tray: ⌘C and ⌘V copy files to and from the Finder (FT-67); Space previews all the picked files, stepping with the arrows (FT-68).
- Tray: ⌘⌫ deletes the picked files, or the one you clicked, as in the Finder; a clicked file grows a little more than before (FT-75).
- Tray: ⌘Z brings back files moved to the Trash from the Tray, and files taken out of it (FT-71).
- Tray, right click: Open With (FT-69), Compress (FT-70), Copy Path and Duplicate (FT-72), Share with AirDrop, Mail or Messages (FT-74), and New Folder with Selection in a folder of the large Tray (FT-73). The module's tips and the help say all this.

## [1.77.0] - 2026-12-24

Public release: delete several Tray files at once, or by dragging, and calmer strips while you drag.

### Added

- Tray: pick several files (⌘-click, ⇧-click for a range, ⌘A) and delete them together with ⌫, the bar under the files or a right click, in the small and the large view. Tray files only leave the tray; files of a folder or Screenshots go to the Trash. A file in a folder's tab also has Move to Trash in its right-click menu. The module's tip and the help say so (FT-59).
- Tray: while you drag a file, a delete strip like Convert and AirDrop shows under the module, in the small and the large view. Let go on it to take the file out of the Tray, or in a folder to move it to the Trash; a picked file takes the other picked ones with it (FT-61).

### Changed

- Tray: while a file is dragged out, only the side it is over opens wide (Convert or AirDrop); the other stays narrow (FT-60).
- Tray: the strips open and close in one smooth motion, and their text shows only inside its box (FT-62). The edge around them is thinner (FT-63).

### Fixed

- Tray: the large view grew empty edges while a file was dragged out; now Convert and AirDrop are there, under each other on the right (FT-64). Its files were also laid out 40 points wider than their place.

## [1.76.0] - 2026-12-23

Public release: always the newest Claude models, a Claude account choice in the AI module, and a help that knows every setting.

### Added

- AI: with several Claude accounts (Settings › General › AI usage accounts) an account button in the AI module's header, and Claude account in Settings › General › AI, pick which one answers, in Wingmate Help too. The module's tip says so (AI-53).
- Wingmate Help: the guide has a new part, Settings, page by page, with every setting by its name. A test fails when a new or renamed setting is not in the guide (AI-51).

### Changed

- AI: Claude's models are always the newest of each family (now Fable 5.2, Opus 5.6, Sonnet 5.6, Haiku 5.5). The list comes from Anthropic at most every six hours, so a new model needs no update of Wingmate; an older version chosen before becomes the newest one (AI-52).

## [1.75.0] - 2026-12-23

Public release: Claude's usage shows beside the notch while you chat too.

### Changed

- AI usage: Claude's number beside the notch also shows while you chat in the Claude app or on claude.ai, not only while Claude Code works. It appears within about five minutes, once the usage has grown, and goes about twelve minutes after it last grew. The help and the module's tip say so (CL-61).

## [1.74.0] - 2026-12-19

Public release: the hiding space hides everything left of it.

### Changed

- Menu bar: a new app's icon that appears behind the closed hiding space stays hidden and is listed in its menu; it no longer opens the space (MB-42).

### Fixed

- Menu bar: the hiding space hides every icon left of it, also one dropped beside it while it is closed. macOS renumbers the space while the place beside it is searched for, so the search could end without a result and every icon stayed visible; it now follows the space (MB-42).

## [1.73.0] - 2026-12-18

Public release: the hiding space also hides the icon right behind it.

### Fixed

- Menu bar: an icon right behind the hiding space is hidden too. macOS can sort the space by another number than the saved one, so the icon stayed between the space and the invisible items that hide it; the right place is now searched for (MB-41).

## [1.72.0] - 2026-12-18

Public release: the hiding space hides again, the pointer no longer stutters over other apps.

### Fixed

- Menu bar: the hiding space hides again. While open and not yet placed it put itself back into the menu bar every second (macOS 27 forgets a re-added item's place), so icons could not be ⌘-dragged behind it (MB-40).
- The pointer no longer stutters over selectable text and other text in other apps: macOS handed the pointer updates of Wingmate's invisible windows straight to their views, past the earlier fix. Now no window of Wingmate that lets the mouse through reacts to the pointer (D-78).

## [1.71.0] - 2026-12-17

Public release: menu bar icons can be hidden, AI usage at the notch's edge, no flickering pointer over other apps.

### Added

- Menu bar: a hiding space. Icons ⌘-dragged to its left are hidden; a click on it shows and hides them. It has the same styles as a space (also none) and an arrow that shows its state (MB-35, MB-36). Its menu and *Settings › Menu bar* list what is hidden (MB-37), and an icon you never moved, such as a new app's, stays visible (MB-38). User guide and setup text updated.

### Changed

- AI usage alone at the notch's round end sits as close to the edge as a session, a deploy and the music (CL-60).

### Fixed

- The pointer no longer flickers between the arrow and the text cursor over other apps' text fields and links: the notch's invisible window reacted to the mouse it lets through (D-77).
- *Hide when alone* spaces show again on macOS 27 (MB-39).

## [1.70.0] - 2026-12-17

Public release: the menu bar color stays as you set it.

### Fixed

- Menu bar color no longer changes by itself: after picking a color with *Custom…*, clicking into any text field in Wingmate overwrote it with the text's color, and new choices jumped back. The screenshot editor's color had the same fault (MB-34).
- Menu bar color no longer gets stuck under the Dev build: Wingmate Dev's menu bar settings put a second tint over the real menu bar, which the installed app could not change. A display whose menu bar macOS reports late gets its color within a second (MB-33).

## [1.69.0] - 2026-12-17

Public release: smoother pill, opening and closing, Claude no longer comes forward by itself, Screen Time on macOS 27.

### Changed

- Modules in the pill: on opening the icons glide evenly to their exact places in the top row; the row's capsule and the selected module's background fade in around them once they are there (D-76).
- Dev build: `dev.sh` starts Wingmate Dev in the background; it no longer brings the Claude app forward or switches Space (U-24).
- Claude asks / Claude needs you: pointing at the line no longer brings the asking app forward, only a click does (CQ-3). User guide updated.

### Fixed

- Smoother opening and closing: pointing at a module in the pill builds only that one, the keyboard is handed back after the closing animation instead of during it, and long notes no longer hold the opening up (D-76).
- Mission Control: the notch and the pill leave at once with the trackpad swipe again (N-71).
- Screen Time shows data on macOS 27, which lets no app read Screen Time's own database: app and website use comes from macOS's other local record. Categories, pickups and notifications are not in it, so their places are hidden (SY-28). User guide updated.

## [1.68.0] - 2026-12-17

Public release: a search over apps, settings, files, the clipboard and more, Screen Time as a tab of System, a monochrome music player.

### Added

- Search: a new module with one field over apps, settings, files, clipboard, notes, reminders, calendar, shortcuts and AI chats, grouped by source; only the search bar shows until something is found; it can have its own shortcut (SF-1…SF-8). Tour, tip and user guide updated.
- Screen Time: a new tab of System with what macOS recorded on this Mac: total, hours or days, apps, websites, categories, pickups and notifications (SY-21…SY-27). Tour, tip and user guide updated.
- Monochrome music player (Settings › Appearance): moving bars instead of the cover, the progress line in the glass's tint (MU-23…MU-25). User guide updated.

## [1.67.0] - 2026-12-16

Public release: the playing song in a capsule at the left end, modules in the pill step forward under the pointer, steadier gradient with Follow the notch, sharp switchers.

### Changed

- Modules in the pill: at rest they are fainter and a little smaller than what stands at the pill's ends; pointing at them swaps the two in 0.18 s. The pointed icon is white without a round background, its neighbours a little brighter than the rest (D-75). User guide updated.
- The playing song stands at the far left end beside the closed notch, after the app badges, in a capsule the size and shape of the AI usage's: the cover inside, the outline fills as the song plays. At a round end it follows the curve as the deploy does on the right. No thin line between the badges and the icons any more (MU-22). User guide and the Music tip updated.
- Follow the notch: the menu bar gradient reaches the outer colours 300 points from the notch's edges, the same with the notch empty, with icons or open (MB-32). User guide updated.

### Fixed

- Glass pill: the corners on one side no longer turn lighter while switching Spaces; its edges always stand on whole pixels (D-74).
- Window switcher and module switcher: the highlighted entry stays sharp after it grows, both its text and its picture (AS-31).

## [1.66.0] - 2026-12-15

Public release: modules in the middle of the pill, Teams notifications and badge, no stutter with Follow the notch, wider Tray tiles.

### Added

- Large Tray: a button beside Locations › Trash empties the Trash, the same as the Empty Trash toggle: the first click asks, the second empties (FT-57). User guide updated.
- Modules in the pill (Settings › Appearance, pill on displays without a notch): the top row's modules stand in the middle of the resting pill. Swipe down on one, rest on it (when the notch opens on hover) or click it to open it; the icons swim out to their places in the top row, which appears once they are there (D-71…D-73). User guide updated.

### Changed

- Tray: pointing at a file never shows its name or path any more, in either view (FT-56). User guide updated.
- Tray tiles: one click widens the file's tile so its whole name fits; nothing moves down (FT-58). User guide updated.
- Settings in the notch close with a swipe up, like every module (N-70). User guide updated.
- Follow the notch: the menu bar gradient starts further in, so less of the middle colour reaches out beside the notch (MB-31).

### Fixed

- Glass pill: its corners no longer turn lighter while switching Spaces (D-70).
- The notch no longer stutters while opening with the menu bar gradient's Follow the notch on (MB-30).
- Teams: the app's notifications show by default, and its badge counts unread chats even while Teams has its chat list folded; the Teams tab and Settings › Chats say so and can unfold it (MT-24, MT-25). User guide updated.

## [1.65.0] - 2026-12-15

Public release: every open task in the tasks drop-down, a longer gradient from behind the notch, no movement on a Space switch without a notch.

### Changed

- The tasks counter's drop-down lists every open task, not only today's: the nearest due first, the undated last; its header says "2 due today · 7 open". The counter's number is unchanged (R-49). User guide updated.
- Menu bar colour: with Follow the notch the gradient starts behind the notch, is halfway to the outer colours at its edges and runs as long as the plain Center gradient, instead of a 16 point fade (MB-29). User guide updated.

### Fixed

- On a display without a notch nothing moves on a Space switch: the pill no longer draws in, and the menu bar colour's strips are not built again (N-69).

## [1.64.0] - 2026-12-15

Public release: the menu bar gradient moves with the notch, the meeting countdown sits at the round end.

### Changed

- Menu bar colour: Follow the notch runs the middle colour to the notch's edges as they are drawn now (icons, countdowns, unfolded parts, the open panel), each side on its own, and moves with the notch's own animation, frame by frame (MB-28). User guide updated.
- A meeting's countdown at the end of a rounded notch or pill sits right at its edge, like a deploy's half circle (K-42). User guide updated.
- Wingmate Dev: the window's menu bar strip shows the menu bar colour (U-34).

## [1.63.0] - 2026-12-14

Public release: Claude's whole request drops down with its buttons, Liquid glass in the menu bar's colour under Appearance, a short fade beside the notch, Spencer keeps every display.

Also in it: automated UI tests, several agents in one repository, the notch opens where it was touched, stuck device notices fixed, no Contacts prompt during a call.

### Added

- Automated UI tests (U-25…U-28): a `WingmateUITests` target runs the Debug app as a separate UITest build (own bundle id `com.peterkereki.Wingmate.uitest`, settings emptied at each start, `-uiTesting`: no background service, fixed AI usage and battery data, commands from the tests as a distributed notification for the drop-downs). Covers opening and closing the notch, the icon row, every module small and large, every Settings tab, the tour, What's new, and Claude needs you / Spencer countdown / download under and beside the notch. They are slow, so they run only when the owner asks: `scripts/uitest.sh` here, `scripts/uitest.sh github` on a GitHub Actions Mac (`UI tests` workflow); never by themselves or by a release (U-28). Beside the notch Spencer's countdown is only checked to show: its swipe up cannot be made by XCUITest. SL-4 now says that beside the notch only a swipe up stops the countdown (no Cancel, no X). A unit test checks that every module and Settings tab is in the UI tests.

- Several agents in one repository (U-29…U-33): a Claude Code hook (`scripts/agents.py`, `.claude/settings.json`) blocks git commands that would take or drop other agents' work, allows one release at a time, records which files each session edits, tells a new session who else works here, and refuses editing a file another session has uncommitted changes in. `dev.sh` does not replace another worktree's Dev app; `check.sh` builds per worktree and waits for a check already running. The Sessions list shows each session's uncommitted files, orange when two sessions changed the same one.

### Changed

- The notch opens from where the pointer touched it, not always from its middle (N-68). What's new: "Opens where you point" and "Agents' files in Sessions".

### Fixed

- No Contacts prompt during a call (P-11): looking up the caller never asks for the permission by itself (it popped up on every call, e.g. from Wingmate Dev, which has its own permissions); only the Grant button and the tour ask.

- A device notice such as "Sound now plays here" (or another timed pop-up) no longer stays for good: a notch that stops or hides lets go of the pointer's hold, and a hold ends after 2 minutes at most (E-53).

### Changed

- Claude asks / Claude needs you: the notice drops down with the whole request (full command, path, URL or question) and its buttons under it, beside the notch too (CQ-10). User guide and the Settings › General note updated.

- Menu bar colour: Follow the notch fades the middle colour into the outer colours over 16 points just past the notch's edges, then the outer colours stay solid (MB-27). User guide updated.
- Liquid glass in the menu bar's colour moved to Settings › Appearance as Glass in the menu bar's color, Liquid glass only; black colours are left out of the mix (MB-26). User guide updated.

### Fixed

- Spencer: a layout is restored or updated only with all its displays connected, read right before the command; otherwise Spencer saved it without the missing monitor and refused it afterwards (SL-17). `spencer.log` notes when a layout's display count changes. User guide updated.

### Specified

- Automated UI test suite, run in GitHub Actions before every public release (U-25…U-28).

## [1.62.0] - 2026-12-14

Public release: the menu bar gradient follows the notch, the notch's glass can take the menu bar's colour, Settings buttons in What's new, calmer hover, quicker first swipes, steady button menus.

### Added

- Menu bar colour: with the Center gradient, Follow the notch keeps the middle colour exactly as wide as the notch and lets the outer colours rise right after its edges (MB-24). User guide updated.
- Menu bar colour: Tint the notch's glass with this color gives the glass designs the menu bar's colour instead of the accent (MB-25). User guide updated.
- What's new: a line about a new setting has a Settings button that opens its page (WN-12). User guide updated.

### Changed

- Notch: on hover only the still icons beside the notch grow (battery, tasks, tools, cleaner, focus, watching); meeting countdowns, Claude / AI rings, Teams, Stats, music and recording only brighten (N-66).
- Dev build: `dev.sh` brings the Claude app forward first, so the Dev window opens on its Space (U-24).

### Fixed

- Module switcher: the row is built ahead, unseen, and filled as the fingers land, so the first three-finger swipe up after a pause is as quick as the others (QS-21).
- Notch: while the pointer waits on the closed notch, the module a smart opening will bring is built ahead, not the last one, so the first swipe down opens at once (N-67).
- iPad and other button menus: the menu's top keeps below the menu bar band and the menu window's own margin, so it no longer gets a scroll arrow and slides down a row on hover (TB-15).

## [1.61.0] - 2026-12-14

Public release: sharp items beside the notch, icons grow on hover, the module switcher from a closed notch, no menu bar colour over full-screen apps.

### Changed

- Notch: the items beside a tall MacBook notch are drawn at their own size again (1×), so they are sharp; the enlargement of 1.58.0 is gone (N-65). User guide updated.
- Notch: every icon beside the closed notch (tasks, reminders, battery, Claude, meeting, timer…) grows a little and brightens on hover, like the badges (N-64).

### Fixed

- Module switcher: a three-finger swipe up with the pointer away from the notch shows the module row with its icons and highlight again, instead of the last module see-through over an empty row; the window switcher opens the same way (QS-20).
- Menu bar colour: the tinted strip is hidden on a display while a full-screen app is in front there, whatever the notch's own full-screen setting (MB-23). User guide updated.

## [1.60.0] - 2026-12-14

Public release: the Microsoft Teams app is read again.

### Fixed

- Teams: the Microsoft Teams app (version 26304 and later) is read again, so its chats and notifications show, whether its window is in front or behind another; when it cannot be read, teams.log says why in one line (MT-23).
- Teams: its window is found again now that the web Teams titles its tab just "Teams", whether the window is in front or behind another; a Teams tab active in one Ardia window no longer counts as a background tab (MT-22).

## [1.59.0] - 2026-12-14

Public release: sharper and a little smaller items beside a tall MacBook notch.

### Changed

- Notch: beside a tall MacBook notch the enlarged items are sharp again (drawn at the larger resolution instead of stretched) and a little smaller, at most 1.125× (1.19× before beside a 37.5-point notch) (N-63). User guide updated.

## [1.58.0] - 2026-12-14

Public release: larger items beside a tall MacBook notch, and calendar invitations are no longer taken for calls.

### Changed

- Notch: on a MacBook whose notch is taller than 32 points, everything beside it (badges, icons, rings, times) is larger in proportion, so it fills the notch's height, e.g. 1.19× beside a 37.5-point notch; the pill and 32-point notches are unchanged. Hover, clicks and fitting beside the menu bar follow the same size. The Dev window imitates this Mac's own notch height (N-62). User guide updated.

### Fixed

- Calls: a calendar invitation (its Accept and Decline buttons) no longer shows in the notch as an incoming call, with another notification's text as the caller, and its macOS banner is no longer hidden; it happened most when several notifications arrived at once (P-10).

## [1.57.0] - 2026-12-13

Public release: a Raised pill switch, a smoother pill on displays that are not Retina, and even spacing beside the notch.

### Added

- Appearance: Raised pill switch (on by default): off, the resting pill is flat again, without the rim light and the shadow (D-69). User guide updated.

### Fixed

- Notch: on a display that is not Retina, the raised pill's rim light is one whole pixel at three quarters of the strength, so its rounded ends no longer look jagged (D-68).
- Notch: the same space between every item beside the notch, as between the badges: the Tools (timer, muted microphone, Keep Awake), Teams meeting, screen watch, Focus and battery items no longer carry empty space, e.g. 10 points more before the AI usage (N-61).

## [1.56.0] - 2026-12-13

Public release: no more stalls in the notch with a customised pointer, and a raised pill.

### Changed

- Notch: on a display without a notch, the resting pill looks raised a little off the menu bar: the open panel's rim light, no stronger, and a faint shadow under it; it fades as the pill opens (D-67). User guide updated.

### Fixed

- Notch: opening, closing, switching modules and scrolling no longer stall for 0.1–0.4 s with a customised pointer (Accessibility › Pointer colour or size): the panel set the pointer on every mouse move and 20 times a second, and macOS redrew it each time; now only when it changes, and every half second at most otherwise (RF-24).
- Stats: the free disk space is read off the main thread, which held the notch for about 40 ms every 10 s (RF-24).
- Focus follows mouse: a pointer resting on the notch no longer makes it list every window first (RF-24).

## [1.55.0] - 2026-12-13

Public release: the sessions sit at a rounded notch's end, and Notes edits go both ways without loss.

### Changed

- Notch: with a rounded notch or a pill, the Claude sessions' half circle sits at the right end, as close to its curve as above and below, with no empty space after it (CL-59).

### Fixed

- Tray: a password-protected zip asks for its password on every macOS version, not only where ditto names it (FT-48).
- Notes: closing the notch saves a note right away, one with checkboxes too; what is written in Apple Notes shows in the open note within seconds, so edits here no longer run into an older version; a refresh never replaces text not yet saved; a checkbox save cut short is restored when Wingmate starts; save conflicts and errors go to `notes.log` (J-37).

- Deploys: the pulsing step beside the notch no longer redraws the whole notch on every frame during a deploy and for a minute after it (B-21).

## [1.54.0] - 2026-12-12

Public release: lists in modules fold, the keyboard follows the mouse off an open notch, and a smoother notch after new messages.

### Added

- Lists in modules fold: a click on Favorites or Notes (Notes), Favorites (AI), Favourites or Locations (large Tray), Recent or All shortcuts (Shortcuts) hides or shows that part, and it stays so (D-66). User guide and module description updated.

### Fixed

- Notes: a favorite note shows both under Favorites and in its folder's list; its second row was empty (J-35).
- Keyboard: with a typing module open (e.g. Notes, pinned), the window under the pointer, or the one clicked, gets the keyboard; back on the notch, typing goes on where it stood (F-22).

- Notch: opening Notes, scrolling its list and everything else in the notch no longer stutters for five minutes after a new message: the pulsing badge redrew the whole notch on every frame (B-21).
- Badges: when the Dock does not answer for a moment, the badges shown no longer pulse as new (B-21).
- Notes: opening it again leaves an unchanged note as it is, without loading it during the opening (J-36).

### Removed

- Notes: Paste as Note (J-13).

## [1.53.0] - 2026-12-12

Public release: favorite notes, calmer and evenly sized AI sessions and icons beside the notch, no keychain password after updates.

### Added

- Notes: favorite notes: right-click a note › Add to Favorites, and it also shows under Favorites at the top of the list, whichever folder is chosen (J-35). User guide and module description updated.
- Home: the Favorite notes tile opens a favorite with one click, also during a meeting (HT-95).

### Changed

- Indicators: the icons right of the notch (AI sessions, tasks, Focus, countdown, muted microphone, Keep Awake) are as large as the badges' symbols on the left, in the notch and in a pill (CL-56).
- AI usage: each session beside the notch is a half circle coming out from behind the usage capsule or the session before it, in the same solid grey line; dots show only a deploy's steps. Every frame is as wide as what it holds, so a long step count is never shrunk (CL-57). User guide updated.

### Fixed

- AI usage: macOS no longer asks for the keychain password for an added Claude account after every update, even with Always Allow; it may ask one last time when this version takes the sign-in over (CL-58).

## [1.52.0] - 2026-12-12

Public release: the Google Chat app's version is right after an update.

### Fixed

- Google Chat: after updating the Google Chat app, Settings › Chats shows its new version at once, not the old one with an Update button until Wingmate restarts (GW-47).

## [1.51.0] - 2026-12-12

Public release: glass everywhere in the glass designs, notes from Apple Notes can be edited, and a smoother window switcher.

### Added

- Design: with Liquid glass, what stands beside the resting notch (music, reminders, indicators, badges) is glass too, on every display (D-63). User guide updated.

### Changed

- Design: with Black to glass and Black over glass everything under the menu bar's line is glass; the Black notifications under the notch switch is gone. The open panel's top row is always as black as the closed notch, whatever the panel's opacity (D-62). User guide updated.
- Design: the menu bar icons' panels (Calculator, Notes, Reminders, AI, Usage) are glass too in the glass designs (D-65). User guide updated.
- Notes: notes with lists (also indented), links behind words or underlined text can be edited without the Wingmate Checkboxes shortcut and stay real lists and links in Notes; only a table, picture, attachment, a link inside Notes or a password keeps a note read-only. The shortcut runs only to save a note with checkboxes, once after a longer pause or when the note or the notch is left, so its live activity shows far less (J-33). User guide updated.

### Fixed

- Design: after the window or module switcher closes, a closed notch made of glass keeps its glass and frame instead of getting them back half a second later (D-64).
- Window switcher: the first opening no longer stutters: the list is built ahead, and new previews wait until it has dropped down (AS-30).
- Notes: opening a note never runs the Wingmate Checkboxes shortcut, so its live activity does not show; under a note that can't be edited a strip says so, with Open in Notes, or Open Settings when only Full Disk Access is missing (J-34). User guide updated.

## [1.50.0] - 2026-12-12

Public release: notes for your meetings, checkboxes both ways with Apple Notes, track changes with a swipe, and less work in the background.

### Added

- Notes: a meeting view, one low row with the note's name and two lines of its text, from a button beside the formatting bar. Opened during a meeting, Notes shows it by itself with a new note named after the meeting, saved only once something is written, and removed again when it is emptied (J-26); with several meetings at once the name is a menu to choose from. It keeps the notch open, and an enlarged view goes back to its low size when the pointer leaves (J-19…J-22). Tour text and user guide updated.
- Notes: the checkboxes and lists of Apple Notes can be edited and ticked in Wingmate, and Wingmate's to-dos become real checkboxes in Notes, through a shortcut added once (J-31). Settings › Modules › Notes checkboxes adds it, and a thin strip offers it on a note that needs it (J-32). User guide updated.
- Settings › Calendar › Meeting notes: the Notes folder for each calendar's meetings (J-23).
- Music: over the player that drops down from the cover a sideways swipe changes the track, left the next, right the previous (MU-20). User guide updated.
- Music: New track can stand beside the notch on its own: Pop up, Beside the notch or Off (MU-21). User guide updated.

### Changed

- Notes: as wide as the other modules by default, with a narrower list; the line between the list and the text can be dragged, and its place is kept (J-25). User guide updated.
- Notes: no messages in the bottom corner (a problem stands under the note's name), a lower formatting bar with rounded highlights, the selected note in the neutral colour of the other modules (J-27, J-28).
- Notes: the meeting view switched off stays off until the next meeting (J-28).
- Design: notifications of the AI apps (Claude, ChatGPT, Gemini) have the chosen design also with Black notifications under the notch on (D-60).
- Notch: the long swipe down (Down (long)) needs twice the swipe, about 320 pt instead of 160 (N-60). User guide updated.

### Fixed

- Notes: a note with an emoji is not loaded into the editor again at every refresh; over a read-only note the pointer is steadily the arrow (J-29), also over the circles of to-do items (J-30).
- Notes: the pointer over the text is steadily the text cursor, without flicking to the arrow (D-59); the resize cursor shows over the line between the list and the text (D-61).
- Notch: opening is smooth again, most of all for Notes: only the shown module is built while the notch opens, its unseen neighbours after it (RF-22).
- Performance: much less work in the background while a Claude Code session runs and the mouse moves; sessions' transcripts, sound apps, free disk space and Teams are looked at only when needed (RF-23).

## [1.49.0] - 2026-12-12

Public release: everything that drops down or unfolds from the closed notch has the chosen design.

### Changed

- Design: AI usage, sessions, meetings, music, stats, battery, tools and the other indicators' drop-downs, and the notices (Wingmate updated, Claude or ChatGPT finished, downloads) have the chosen design under the closed notch, like a badge's list; they were black (D-58).
- Design: with Liquid glass, the Wings, small notices beside the notch, the volume and brightness display and calls are glass too, and notifications under the notch are glass all over instead of keeping a black top (D-58). User guide updated.

## [1.48.0] - 2026-12-11

Public release: an account signed in again is listed once in AI usage, and the Dev build no longer renews sign-ins.

### Fixed

- AI usage: signing in again with an account that is already added replaces its sign-in instead of adding it a second time ("name" and "name 2"); such copies are merged into one at launch (CL-54).
- AI usage: the Wingmate Dev build no longer renews Claude Code's or an added account's sign-in; with two apps renewing the same rotating refresh token, the sign-in was revoked and Claude Code had to log in again (CL-55).

## [1.47.0] - 2026-12-11

Public release: a glass pill and its own design on external displays, Black over glass line fixed on the pill, Notes Save to Folder and a Scratchpad title line, a large Tray list with columns and Finder Favourites, deletions in Notes reach Wingmate, dotted joins between session frames.

### Fixed

- Notes: a note deleted in the Notes app leaves Wingmate's list within seconds while the notes are shown; if it was open, the Scratchpad opens instead (J-15).
- Clipboard: copied images stay images in the history after newer copies; the Wingmate Dev build keeps its own clipboard folder, so the two apps no longer remove each other's images (CB-24).
- Notch: after a module opened by a swipe direction is closed with a swipe up, the direction icons no longer show while the pointer stays on the notch (N-58).
- Notch: with Black over glass on a pill, the line between the black and the glass sits on the menu bar's line again, not 3 pt below it (D-55).

### Changed

- Notes: the "Changes are saved to Notes automatically" text is gone from the bottom left; drafts still say so (J-18).
- Sessions: the line between two session frames is dotted at the top and bottom, like the one between the usage and the first session (CL-53).
- Notch: the long swipe down (Down (long)) needs a much longer swipe, about 160 pt instead of 90 (N-59). User guide updated.
- Tray: the large view's Favourites are the Finder sidebar's, kept the same both ways; the + at the right of Favourites picks folders to add, right-click adds or removes one. A Locations group holds iCloud Drive, the home folder and the Trash, read through the Finder when macOS keeps it closed (FT-54, FT-55). User guide updated.

### Added

- Dev build: Display › External Display (No Notch) shows the Dev window as an external display, so the pill can be tried there (U-23).
- Notes: Save to Folder left of Save to Notes saves the Scratchpad as a new note in a folder picked from a menu; Save to Notes still saves to the selected folder (J-16). User guide updated.
- Notes: the Scratchpad's first line is a large title as in Notes; after Enter the text is normal size (J-17). User guide updated.
- Automations: Design on external displays gives displays without a notch their own design; the Mac's display keeps the Appearance one (D-56). User guide updated; the tour and tips did not need a change.
- Appearance: Glass pill turns the resting pill on an external display into the open panel's liquid glass with its soft rim when the design there is Liquid glass (D-57). User guide updated.
- Tray: the large view's list has Name, Size, Kind and Date Added columns with adjustable widths, sorting by a click on a column title (up, down, back to the usual order), and folders that open beneath themselves with an arrow (FT-50…FT-53). User guide updated; the tour and the Tray tip did not need a change.

## [1.46.0] - 2026-12-11

Public release: sessions drop down on their own on the first hover, stronger dots and a little room between session frames, Teams read behind other windows, notifications wait for an open drop-down.

### Fixed

- Sessions: the first hover over a project's ring drops down only that project's sessions; the other project's no longer flash in first (CL-50).
- Teams: the Teams app's window is read while another app's window is in front of it, like Google Chat (MT-21).
- Notifications: a new notification no longer covers a drop-down under the pointer (sessions, AI usage, tasks, a badge's list); it shows once the pointer leaves (PV-78).
- Sessions: the dots between the AI usage and the sessions are as strong as the lines between sessions (CL-51); a little more room between two sessions' frames (CL-52).

## [1.45.0] - 2026-12-11

Public release: zips open in the Tray without a Finder window, password zips, folders from the small Tray in the large view, New task always on top with pickers that fit smoothly, new app icon layout.

### Changed

- Reminders: New task is always the first row of a list, no scrolling to it (R-48). Its day and time pickers fit: the notch grows smoothly once when they open, a month or time opened later is scrolled to, and Enter brings the notch back to its size (R-47). Tour texts, tip and user guide updated.

### Added

- Tray: double-clicking a zip unzips it next to the zip without Archive Utility or a Finder window, puts a tray zip's contents into the Tray and steps into them in the large view; password zips ask in the usual macOS password window (FT-44…FT-49). A folder double-clicked in the small Tray opens in the large view (FT-46). User guide updated.
- New app icon layout: the black notch is as wide as the icon and reaches its middle, with a large rounded bottom; the two Wings pills sit below it (G-10).

## [1.44.0] - 2026-12-11

Public release: a long swipe down with its own module, one-module swipe directions without icons, Google Chat cards that stay open after sending.

### Added

- Settings › Modules › Swipe directions › Down (long): a short swipe down opens the last module, a longer one shows the set module's icon under the notch and opens it (N-57). Help and What's new mention it.

### Changed

- A swipe direction with only one module shows no icons and opens it as soon as the direction is set (N-56).

### Fixed

- A Google Chat card being answered no longer disappears when the web app clears its notification: more messages can be sent, as with Beeper (E-52).

## [1.43.0] - 2026-12-11

Public release: Automations ("When… do…" rules), a third sideways swipe module with a wide middle, an exact Gmail count, clearer swipe icons and session dots.

### Added

- Settings › Automations: "When… do…" rules. Triggers: a time every day, an app opens or quits, the charger, a display, unlocking, a meeting's start or end. Actions: turn a Focus on or off, run a shortcut, open a module, open an app, restore a Spencer layout (AU-1…AU-8). Help mentions it.
- Automations on/off for all rules at once: at the top of Settings › Automations, as the Automations quick toggle, and as a lightning button beside the notch (a touch larger, so it looks as big as its neighbours) whose menu also switches single rules and opens the settings (AU-9, AU-10). Help mentions it.
- A third module for a sideways swipe: Left/Right (longest) in Settings › Modules › Swipe directions, listed left short to longest, then right (N-55). Help mentions it.

### Changed

- A sideways swipe over the closed notch can cross the start to the other side: pulled back to the start nothing is picked, carried on, the other side's icons show and pick (N-52); back near the start a wide middle (about 45 pt either way) shows no icons and picks nothing (N-54). Help mentions it.
- The swipe-direction icons by the closed notch have no dark backdrop: grey, the picked one white; the Notes icon is no longer cut on its right (N-50). Help mentions it.

### Fixed

- The dots between the AI usage and the sessions are as strong as the lines: a lighter grey, on whole points (CL-49).
- A swipe that opened nothing no longer shows its side's icons for a moment at the next swipe to the other side (N-53).
- The Gmail badge counts unread conversations, as Gmail does: two unread messages in one thread, or Mail's copies of one message, count once; the list shows one row per thread (GM-20). Help mentions it.

## [1.42.0] - 2026-12-11

Public release: the Cleaner's password dialog shows, swiped sessions stay away, sessions working again lose their green tick.

### Fixed

- The Cleaner's password dialog now really shows for apps that need one (e.g. installed by root): the system's administrator dialog moves them to the Trash (TT-35).
- A running Claude Code session swiped away stays away: its process is no longer listed again in its place, and its next steps do not bring it back; a new prompt does (CL-47). Help mentions it.
- A stopped session that goes on working without a new prompt (woken by its background task) shows as working again within 10 seconds instead of keeping its green tick (CL-48). Help mentions it.

## [1.41.0] - 2026-12-11

Public release: the Cleaner removes apps that need a password, a dotted line between the AI usage and the sessions.

### Changed

- Between the AI usage and the Claude Code sessions beside the closed notch the joining line is dotted, grey like before, like a deploy's dots (CL-46). Help mentions it.

### Fixed

- The Cleaner removes an app that the Finder deletes only with a password: the system's password dialog shows, and the notch stays pinned until it closes, then waits open until the pointer is back (TT-34). Help mentions it.

## [1.40.0] - 2026-12-11

Public release: the notch opens the module of the swipe's direction, Wingmate Dev takes the shortcuts and swipes while the pointer is on it, round top corners on wide modules, a smoother large Tray.

### Added

- The swipe that opens the closed notch picks the module by its direction: down the last one, down-left and down-right one each, left and right a short and a long swipe one each, set in Settings › Modules › Swipe directions. The direction is set after a short swipe, and the swipe then only picks among that direction's modules; their icons show beside the notch (sideways) or on its bottom edge near the corner (diagonally), none for down. Pulling back steps the pick back to the short one and then to none, so nothing opens. The module opens when the fingers are lifted and the icons go at once; swiping back up cancels (N-47…N-51). Help and the tour's opening step mention it.
- Wingmate Dev: while the pointer is on its window, the shortcuts and the trackpad swipes (window and module switcher) go to the Dev build and the Wingmate in the notch ignores them; elsewhere they go to the Wingmate in the notch (U-22). The notch's side of this works from the next release on.

### Changed

- A module wider than the top row (the notch and its icons) gets round top corners like its bottom ones; a module of the normal width keeps square top corners (M-31). Help mentions it.

### Fixed

- The Tray's large view opens smoothly (notch pulled down, button, or the large/small toggle): its sidebar and grid are laid out for the final size at once instead of on every frame (FT-43).

## [1.39.0] - 2026-12-10

Public release: the tour's Full setup, Terminal extras (done mark, saved commands, find, copy output, restored tabs, split view, Explain error, Claude Code), Dock without delay, sessions always swipe away and old ones stay gone, the top row beside the notch, a clearer page link field.

### Fixed

- ⌘D in the Terminal is smooth: the panel and the second shell animate together, and the shells reflow once at the end instead of every frame, the black background filling the new size at once (TE-19).
- The top row's icons stay beside the notch when a module grows, instead of moving to the panel's edges (M-30).
- Sessions can always be swiped away with two fingers up, whatever the drop-down shows: the row under the pointer, else the top one (CL-44).
- Sessions done (green tick) for ten minutes no longer come back to the drop-down, also Claude Code processes found running long ago; they return only when they work again (CL-45).

### Added

- The tour's Welcome page offers Quick tour (the two-minute tour as before) or Full setup: one page per module with its switch and, once on, all its settings (the same views as in Settings), then the rest of Settings page by page, permissions and the end; a counter instead of dots (OB-39…OB-43). Help and What's new mention it.
- Terminal: a "done" mark beside the notch for commands of 10 s or more (green tick or red cross with the exit code; its own pop-up setting), saved commands under the lightning button (Settings › Modules › Terminal), ⌘F find, Copy last output, tabs restored after a restart, ⌘D split view that makes the module large, Explain error with the AI, and Claude Code in the tab's folder (TE-12…TE-18). zsh gets Wingmate's own ZDOTDIR that loads the user's files and adds two hooks.
- The tour's Power moves step lists the swipe-up modules under the swipe-up switch: pick which ones and drag them into order (OB-44).

### Changed

- Hide Dock hides the Dock with no delay and a quick slide (autohide-delay 0, autohide-time-modifier 0.25, the Dock restarted) (QT-22).
- Settings › Clipboard › Copy the page link too: the site field has a frame and a "Type a site or paste its link here" prompt, so it is clear where to type (CB-23).

## [1.38.0] - 2026-12-10

Public release: the page's link with copies on chosen sites, the Tray as a small Finder, one Claude Code frame per project, sessions only on hover, no X on pop-ups, the screenshot cross at once, New task on top, a steady iPad menu, calls during meetings, Dev build fixes.

### Added
- Tray: an enlarge button beside Tiles | List opens the Tray as a small Finder on the large panel: the Tray, Screenshots and attached folders, then Favourites (Desktop, Documents, Downloads, Home, iCloud Drive) on the left, a folder dropped there is attached; double-click enters a folder, back / forward / up (⌘[ ⌘] ⌘↑) and a clickable path; search by name in the folder and below it; sorting by name, date, size or kind with folders first; Tiles | List; the usual file menu plus Move to Trash and New Folder; resizable on its own (FT-36…FT-42). Help, Tray tip, module description and What's new updated.
- Clipboard: on sites listed in Settings › Clipboard › Copy the page link too (empty by default), a copy made in a scriptable browser (Ardia, Chrome, Arc, Safari…) brings the page's address into the history right under it; only the first copy on a page does, and nothing when the copy is the link itself; cleaned when Clean links when copied is on (CB-17…CB-22). Help, Clipboard tip and What's new updated.

### Fixed
- AI pill: after swiping a session away, the next one drops down under the pointer, so several go in a row without leaving the notch (CL-42).
- A new Claude Code session no longer drops the sessions down by itself: Drop down when a new session starts is now off by default (CL-43). Help and What's new updated.
- AI pill: one frame per project instead of one per Claude Code session, so a new conversation in a project adds no frame; hovering it drops down that project's sessions (CL-40). The drop-down a new session opens by itself shows only its project from the start, not every session first (CL-41). Help and What's new updated.
- Notifications and notices beside or under the closed notch (and the second row under them) no longer have the small X; the two-finger swipe up puts them away. Countdown Cancel, What's new Got it and the wings' app remove button stay (E-51). Help updated.
- Screenshot area and window picking shows the cross cursor at once, also when another app was in front (SH-2b).
- New task from the tasks drop-down: the New task field is the list's first row, ready to type; Enter puts the task in its sorted place and the field stays on top for the next one, until it loses the cursor (R-42). The field takes typing without a click: the notch keeps the keyboard after the click, and focus following the mouse leaves it there while that field is in use (R-43). Enter lets go of the pin, so the notch closes when the pointer leaves (R-44). Reminders pins the notch only from New task, not when opened from its icon, the tasks counter, a swipe or a tile (R-45). The cursor goes to the column showing the list chosen in the drop-down (R-46). Help and What's new updated.
- Dev build: the installed Wingmate's focus following the mouse no longer takes the keyboard from the Dev window, and a field asking for the keys there brings the Dev app forward; the Dev window hands the keys on to its notch (U-17). The Dev build's Dock icon brings its window forward instead of opening Settings, and the Dev build always runs in its window beside the installed Wingmate (U-18). Its settings open in its notch, never in a window of their own (U-19). Starting or stopping the Dev build no longer pops up the installed Wingmate's Settings window: `dev.sh` opens the installed app only when it is not running (U-20). The Dev build logs to ~/Library/Logs/Wingmate Dev, so the two apps no longer overwrite each other's log lines (U-21).
- The iPad button's menu no longer jumps down after it opens: its brightness rows keep the size they opened with (TB-14).
- A call during a meeting, with a notification arriving: after the call the notification and the meeting row take the pointer again; the calls log notes what was under the call card (P-9).

## [1.37.0] - 2026-12-10

Public release: removing Claude Code sessions from the notch, deploys first, New task from the tasks drop-down with a date while adding, steadier badge pulse, no iPad brightness slider, Dev window in the Dock.

### Changed
- AI pill: sessions with a deploy stand right after the usage, the others after them; the drop-down follows the same order (CL-38). Every session row in the drop-down has an X on hover that removes it, and a two-finger swipe up on a single session's drop-down removes that session (CL-39). Help, the AI usage tip and What's new updated.
- Tasks drop-down: a "+ New task" button at the bottom opens Reminders with the first New task field focused (R-40). New task has a calendar button that opens the day picker and a Time switch, so a task gets its date and time as it is added (R-41). Help, the Reminders tip and What's new updated.
- Dev build in a window: it has a Dock icon and its window's close button quits it (U-16).

### Fixed
- App badges kept pulsing when the count went up and down (e.g. Beeper 1 → 2 → 1 → 2): a badge now pulses again only when it grows past its highest number since it appeared or was hovered (B-5c). Help updated.
- The Sidecar iPad no longer shows as a display whose brightness can be set; the Mac cannot set it (H-16). Help updated.

## [1.36.0] - 2026-12-10

Public release: a frame for every Claude Code session, the Google Chat app download, a green tick on Google Chat cards, and a Dev build that keeps its permissions.

### Changed
- AI pill: every running Claude Code session (Terminal, VS Code, Claude app) has its own frame after the usage, not only the current one; when they do not fit before the menu bar's icons the last ones wait behind a "+N", hovering shows them all. Hovering one frame drops down only that session, its name and details (CL-37). The "Claude finished" line stays, switchable in Settings › General (CL-36). Help and the AI usage tip updated.
- Settings › Chats › Google Chat: the installed and newest version of the Google Chat app, with a Download / Update button that installs the newest release from GitHub (Kera77/G-Chat) and reopens the app (GW-46). Help updated.
- Dev build: `scripts/dev.sh` runs it as "Wingmate Dev" (its own name in System Settings' permission lists), quits every Dev copy before starting and keeps macOS from relaunching the build folder's older copy (U-13).
- Google Chat cards: the tick turns green and the card stays for the undo time; a second click on the green tick undoes it (grey again, nothing marked read). Left alone, the card goes and the conversation is read. The "Marked as read" row stays only on Beeper cards (GW-45). Help updated.

## [1.35.0] - 2026-12-10

Public release: per-column Reminders sort and a Completed part, one slider for every display, Keep Awake length on hover, the module pin fix, the 1.34.1 test build and the local Dev build.

### Added
- Local Dev build: `scripts/dev.sh` builds and runs a separate Wingmate Dev copy (own permissions and settings, no self-update, "dev build" in Settings › About) in its own window that imitates a notched display, while the installed Wingmate stays in the notch; global shortcuts, gestures and other system-wide parts stay off there. `scripts/dev.sh copy` first copies the installed Wingmate's settings over, `scripts/dev.sh notch` runs it in the real notch instead, `scripts/dev.sh stop` quits it (U-13, U-15). Approved releases are public by default, test builds only on request (U-13, U-14).

### Changed
- Reminders: each column has its own sort; a foldable Completed part at the bottom of both columns lists everything completed today and the 2 days before, ticked, newest first, from every list (a list column: its own); a click on the tick reopens it. The old show-completed button of the bottom bar is gone (R-38, R-39). Help and the Reminders tip updated.
- Display brightness: with two or more adjustable displays an All Displays slider sets them all at once, in the System module's Displays tile, the iPad menu and Settings › General › Displays (H-15). Help updated.
- Keep Awake without a countdown (Never, Until session ends) names its length after the Stop button when hovered beside the notch, and in the cup's tooltip (KA-20). Help updated.

### Fixed
- Switching modules no longer pins every module: only one whose lock is closed in the settings pins the panel (SC-19).
- Tray: when a dragged file is dropped or the drag ends, the Convert and AirDrop strips slide back into the panel the way they opened, then the glass takes its size (FT-35).
- Google Chat (Mac app): a card opened in the notch to reply no longer vanishes; a conversation the invisible reader window opened stays unread in Wingmate until the reader reloads (it looked read there meanwhile though nothing was marked read). Messages read without a sender heading get the sender from the Home list (GW-44).

## [1.34.0] - 2026-12-10

Public release: Tray side strips under the top row with a soft opening, and Google Chat unread messages that stay.

### Changed
- Tray: while a file is dragged out, Convert and AirDrop open beside the panel under the top row, which keeps its width and place; their content slides out and opens softly, the glass still takes its size at once (FT-34). Help updated; the Tray tip still matches.

### Fixed
- Google Chat (Mac app): after reading a conversation the invisible reader window goes back to Home through the Chat logo (it has no Home item), and the conversation it has open stays unread until a reply or the tick; the badge on the left and the card with sender, message and reply field no longer vanish and come back (GW-43). Help updated.

## [1.33.0] - 2026-12-10

Public release: everything from the 1.32.1–1.32.6 test builds, the Google Chat reader window and the steady Tray side strips.

### Added
- Google Chat Mac app: Wingmate works in the app's invisible reader window, so the visible window never jumps; nothing is marked read by opening, only a reply sent from Wingmate or the tick marks read (GW-39, GW-40). Help and the Google Chat tab's tip updated.
- Google Chat cards made from the sidebar load their unread messages by themselves, without a click (GW-41). Help updated.
- Google Chat tab works like the Teams tab with the Mac app: conversations, the chosen one's messages and a reply field, a hideable list with unread cards (GW-42). Teams and Google Chat share the view. Help and tip updated.
- Google Chat: the native Google Chat Mac app (local.gchat.GoogleChat) is read, counted and answered like the Safari web app; it wins when both run (GW-38). Help updated.
- System: a Devices tile shows every connected device's battery (SY-20). Help updated.
- Tools: dragging a toggle tile above or below the visible rows scrolls the tiles (QT-21). Help updated.
- Tray: dragging a file out opens Convert on the left and AirDrop on the right of the notch; dropping on a format converts, on AirDrop sends (FT-29). Tray tip and help updated.
- System: tiles can be dragged into another order and hidden (right-click › Hide Tile, Options › Tiles) (SY-19). System tip and help updated.
- Tools: a Mixer toggle tile shows only the Music module's Mixer in the notch (QT-20). Help updated.
- Music: a two-finger swipe up hides the new track's announcement (MU-18). Music tip and help updated.
- Tray: Rename in place under the file (Enter saves, Undo in the bar); Change Extension is a submenu of the file type's own extensions, no bar or prompt; Convert To adds GIF, BMP, PDF for images, M4V for video, AIFF for audio, HTML for documents, JPEG pages and text for PDFs (FT-27). Tray tip and help updated.
- Brightness of the built-in display and every external monitor in a new Displays tile in System and at the bottom of the iPad menu (H-14, SY-18, TB-13). Help updated.
- Music plays from any player through the Mac's Now Playing (Apple Music, browsers…), with a preferred player for the empty state and an opt-in Lyrics view on the cover from lrclib (MU-11–MU-14). Music tip and help updated.
- Live bars on the cover beside the notch from a Core Audio process tap, Simple or Off (MU-15); new System Audio Recording permission, listed in Settings › Permissions.
- Mixer tab in Music (macOS 14.2+): per-app volume 0–150%, mute and output, remembered per app, Reset All, pinning; also opens under the volume HUD on hover (AV-1–AV-5). Help updated.
- Tray: Change Extension… and Convert To in the file's right-click menu (FT-24–FT-26); browser download progress beside the notch (FT-21–FT-23). Tray tip and help updated.
- Screenshots: Text, QR Code, Color and Watch modes; watched areas beside the notch (SH-43–SH-46, WA-1–WA-5). Screenshots tip and help updated.
- Clipboard: Clean Link (right-click, Home tile, optional cleaning on copy) with per-site rules (CB-11–CB-16). Clipboard tip and help updated.
- GitHub Copilot CLI and Cursor sessions in the Sessions list, with finish notices (CS-35, CS-36). Help updated.
- External monitors: DDC brightness and speaker volume, software dimming, Settings › General › Displays (H-10–H-13). Help updated.
- Window snapping: edges with a preview, shortcuts (none by default), restore on drag (WS-1–WS-4, WS-6). Help updated.

### Changed
- A two-finger swipe up closes a pinned notch too (N-46). Help updated.
- Keep Awake: Indefinitely is now Never and keeps the display awake too (KA-19). Help and settings text updated.
- Tray: Rename lifts the file to the middle over the blurred files, shows the whole name and selects only the name, as in Finder (FT-30). Help updated.
- Tray: Convert side strip opens smoothly; no green + over the strips (FT-31). Help updated.
- Tools: the timer's own time is minutes with up and down arrows (default 1); the name field is gone (TM-26). Timer tip and help updated.
- Tray: Rename edits only the name, the extension stays (FT-28). Help updated.
- Music: the track-change announcement folds into the notch, then the closed notch unfolds again, instead of a crossfade (MU-16).
- Music: the volume slider is drawn by Wingmate (no accent flash on click) and sets the volume while dragging (MU-17).
- A failed deploy disappears from the sessions five minutes after it failed (CS-37, CS-22). Help updated.
- The "Claude or Codex finished" pop-up event is now "AI session finished"; new Download progress and Watched area events (E-50).

### Fixed
- Tray: the Convert and AirDrop side strips appear and widen at once, so the module keeps its transparency instead of flashing darker while they open (FT-33). Help updated.
- Focus follows mouse no longer closes the password AutoFill pop-up: while it shows, focus stays until a click (F-21). Help updated.
- Tray: dragging a file no longer lights up or names the files it passes over (FT-32). Help updated.
- Module switcher: the swipe up tapped twice; now once, then once per move to another module (QS-19). Help updated.
- Keep Awake: Never (Indefinitely) turned off when Wingmate restarted, so the Mac slept (KA-19).
- Tray: the Rename field lost the keyboard to the file under the pointer and could not be typed in (FT-30).
- Choosing a module set to Pin in the open notch now pins it and the lock shows blue (SC-18). Help updated.
- Tools: the timer field could not be typed into (the Tools module did not take the keyboard) (TM-26).
- Music: a wide cover (YouTube) spilled over the title in the module and the drop-down (MU-19).
- Blurry text in the System tiles and in the Tray, Shortcuts and Toggles grids: whole-point columns, no shrunk values (D-54).
- 1.32.1 did not launch: the app linked the Now Playing adapter instead of only carrying it for perl (MU-11).

### Removed
- Music: Lyrics and the live bars on the cover, with their settings and the bars' audio tap (MU-14, MU-15); System Audio Recording is no longer listed as needed (only the Mixer uses it). Music tip, module text and help updated.

## [1.32.0] - 2026-12-08

Public release: everything from the 1.31.1–1.31.2 test builds.

### Changed
- Black design: a clear grey frame around the open panel like the iPhone's Dynamic Island, fading out at the notch, equally strong all round (D-52, D-53). Help updated.

### Fixed
- The iPad menu (and the other menus under the top row's buttons) stays under its button without a scroll arrow when the pointer goes onto it, also with a hiding menu bar (TB-12).
- A swipe up right after the first opening closes the notch: the rest of the opening swipe no longer counts as a list's scrolling (N-45).
- The notifications module is sharp again on 1× displays: its tab row, header, cards and the Beeper and Teams rows sit on whole points; a test guards it (E-49).

## [1.31.0] - 2026-12-08

Public release: everything from the 1.30.1–1.30.4 test builds and Teams mark as read (MT-20).

### Added
- Teams: the unread cards get a tick, and unread chats in the list a right-click Mark as Read, like the other chat apps; Teams marks the chat read by opening it in the background (MT-20). Teams tip and help updated.
- Teams tab: the chat list can be hidden like Beeper's; then only the unread chats show as cards that open with their messages and a reply field (MT-19). Teams tip and help updated.
- Teams reads the Microsoft Teams app too (first, on any Space), and its tab works like Beeper's: chats on the left (@mentions, then unread, at most 30), the chosen chat's last 20 messages and a reply field on the right, in the wide panel (MT-15, MT-16). The Teams app's badge opens the Teams tab (MT-17); without a readable window the tab shows Teams notifications with a hint (MT-18). Teams tip and help updated.
- A Claude Code session that edited files and has no finished deploy of its project since shows a white box ("Ready · not deployed") instead of the green tick, in the pill and the lists, until it is closed or a deploy finishes; the AI pill stays meanwhile (CS-34).

### Changed
- No shadow around the open panel: it opens in one smooth move without the small jolt at the end (D-51).
- The AI capsules side by side (usage numbers, session, Codex) are joined by the grey line at the top and bottom (CL-34).
- No meeting (video/calendar) or working-Claude icon left of the notch any more; the song cover, recording, low batteries and badges stay (K-41). Help updated.
- AI pill looks like the meeting countdown: each usage number in a 20 pt capsule with the same 2 pt line, grey and font, its outline filling clockwise with the usage (no inner ring); the session gets its own frame of the same size, the deploy's dots on its right half circle (CL-33).
- In Wings the usage number unfolds to the right again beside a session too, showing "Session 42% · Week 18% · resets 14:30" (CL-33).
- The notch opens from the hardware notch's middle to both sides, faster (about 0.13 s) (N-43).
- The window switcher's swipe starts after a shorter travel (AS-28).
- Pin works for modules in the swipe-up row too, and a lock next to the eye in Settings › Modules sets it without opening the row (SC-17).

### Fixed
- The notch (and the switcher's drop-down) opens at once after a pause too: the calendar is re-read in the background, not before the opening (N-44).
- The joining lines between the AI capsules no longer run over the capsules' round ends, so there is no darker double line where they meet (CL-35).
- The short swipe switches to the covered window behind (e.g. Finder, Notes) again, not to the window beside the front one (AS-29).
- The session's unfolded text always fits inside its frame (CL-33).
- Google Chat: conversations are no longer read in the web app by a hover over a notification or by a single card shown open on its own; the web app goes back to Home more reliably and logs why when it stays (GW-37).
- Switching back to a merged module's first tab (Weather → Calendar, Batteries → System, and the AI's tabs) now slides in like switching forward, instead of counting as a jump between modules (D-50). Tour, tips and user guide needed no change.

## [1.30.0] - 2026-12-08

### Changed
- AI pill: a deploy's steps now sit on the right half circle of the session, top to bottom, always 1.5 pt apart (short pills for few steps, dots for many; the arc reaches past the half when needed) and form the pill's right end. The usage ring is its left end; the grey line runs only between the two, the divider stays. When the dots fade, a grey half circle closes the pill (CL-32). Tour and tip unchanged; the user guide updated.

## [1.29.0] - 2026-12-07

Public release: everything from the 1.28.1–1.28.7 test builds, and:

### Fixed
- The sessions drop-down (and any drop-down with a module built behind it) folds smoothly after the pointer leaves: the hidden module and the held row height are released only once the fold has finished (N-42). Tour, tips and user guide needed no change.

From the test builds:

#### Changed
- The AI pill keeps its frame, but the usage number has its own ring again, always showing the usage; with a session beside it, every other AI's ring gets a frame of its own and Claude's ring stands right before its session. The frame no longer shows progress. During a deploy a dot per step sits on a half circle left of the "3/7", from the top down (arcs over eight steps), all green for two seconds once deployed, red for a minute or until hovered after a failure; Codex deploys show the same (CL-31). Tour unchanged; the Sessions tip and the user guide updated.

#### Changed
- Hovering the session icon in the AI pill drops the sessions down with the current one already opened: while it deploys, every step with its state, otherwise its task, step and answer (CS-33).
- In Wings mode, with the session icon in the AI pill, the usage's limits drop down under the number instead of widening to the right, so the pointer can move straight on to the session icon and its list opens (CL-30).

#### Fixed
- Pinching open (or clicking) the tasks drop-down no longer opens an empty grey panel: the module built while the pointer waited stays through the opening (N-41).

Tour unchanged; the AI usage tip and the user guide updated.

#### Changed
- The AI usage ring and the session ring are one pill: the usage number left, a thin divider, the session's icon in its colour right. The pill's outline shows the usage, or the Claude deploy's steps (fading between the two), with the step count ("3/7") in place of the icon; only the number without a session; a Codex deploy gets a small pill of its own (CL-29). Tour unchanged; the AI usage and Sessions tips, the AI module description and the user guide updated.

#### Fixed
- Pinching open a drop-down's module (e.g. Tasks) is quicker: the module is built unseen while the pointer rests on the drop-down, so the panel opens on a ready module (N-40). Tour, tips and user guide needed no change.

#### Fixed
- The session ring beside the AI usage is drawn a point thinner, so it looks as thick as the usage ring; the shared background behind the two rings is now visible on the black notch; the ring's icon (also Working's three dots) sits exactly in the middle (CL-28). Tour, tips and user guide needed no change.

#### Changed
- Hovering a meeting countdown beside the notch, a two-finger swipe up hides it, as its X does (K-40). The Calendar tip and the user guide mention it; the tour needed no change.

#### Fixed
- In the tasks drop-down under the notch the due times stay in one column: rows without the clock and X of an overdue task keep their room empty (R-37).

#### Changed
- The Claude Code session's state beside the AI usage ring is now a ring of the same size (smaller in Pill mode too), with the state's icon in the middle; a soft shared background behind the two rings shows that both belong to the AI (CL-25, CL-26).
- A deploy's steps show on the session ring instead of the usage ring; the usage ring always shows the real usage (CL-25). A Codex deploy gets its own ring after Claude's (CL-27).
- When the work is done the session ring shows a green tick for two minutes, then goes; the usage ring also goes two minutes (was five) after the last working session (CL-27). The user guide is updated; the tour and the tips needed no change.

#### Changed
- With small notices *Beside the notch*, a notification that arrives while the pointer is on the closed notch waits and pops up once the pointer leaves the notch (PV-76). The user guide mentions it.
- Where the **Join** button's text does not fit (e.g. on the wings beside the notch), only the camera icon shows; its tooltip says Join (PV-77).

## [1.28.0] - 2026-12-07

Public release: everything from the 1.27.1–1.27.3 test builds, and:

### Changed
- The design refinements are always on; the *Design refinements* switch is gone. Buttons squeeze a little more on press, hovered Toggles tiles that are on get a brighter blue, and list hairlines are a bit stronger; the glow under the Black over glass line stays (D-49). The user guide no longer mentions the switch.

### Fixed
- The AI ring beside the notch said "Usage high" on hover when the session had not started yet (no reset time); it now shows the session's real share, e.g. "Session 0% · Week 51%" (PV-58).

## [1.27.3] - 2026-12-06

### Added
- Settings › Appearance › **Design refinements** (trial, off by default), to compare with the current look: a soft glow under the Black over glass line, a lighter blue instead of a white layer on hovered Toggles tiles that are on, a small springy squeeze on pressed buttons, hairlines instead of filled boxes between the calendar list and clipboard rows (Black and Black over glass), and a crossfade on the module's content when switching modules (D-43…D-48). The user guide mentions the toggle.

## [1.27.2] - 2026-12-06

### Removed
- The Liquid glass style from 1.27.1 (LG-1…LG-9) is gone: Appearance shows the Wingmate designs as before, and the *Glass* design is called **Liquid glass** again. The tour and the user guide are back to the design picker. A stored Liquid glass style falls back to Black.

### Changed
- Black over glass: the line between the black and the glass, and its shadow, are about half as strong (D-42).
- Toggles page: every tile's circle lights up on hover, like the other notch buttons (QT-19).

## [1.27.1] - 2026-12-06

### Added
- Settings › Appearance › Style: **Wingmate** (the designs so far) or **Liquid glass** (macOS 26), and each shows only its own settings. Liquid glass makes the whole open panel the system's glass with its own bright edge. Capsule and round buttons, the chosen tab and module capsule, and the module strip's circles are interactive glass, and the strip's circles part from the notch like drops. Scrolled content fades softly at the top, and corners are a step rounder (8/10/16). There is one Clear ↔ Tinted slider instead of opacity, Crisp look and accent. Switching back brings back the Wingmate design (LG-1, LG-3…LG-9).

### Changed
- The Wingmate style's *Liquid glass* design is now called **Glass** (LG-2).
- The tour's Make it yours step shows the Style picker, with the designs under it in the Wingmate style; the user guide is updated too (OB-20).

## [1.27.0] - 2026-12-06

Public release: everything from the 1.26.1 and 1.26.2 test builds, and:

### Added
- AI Usage has a Gemini tab: its limits come from `agy usage --json` (weekly per model group). Gemini's weekly limit stands as its ring beside the notch while the Antigravity CLI is in use, pinned, or above 70%, after Claude's and ChatGPT's; its own Show at notch; also on the Home AI tile and in Wings (AI-49).
- Keep awake's Until session ends waits for Gemini sessions too (the CLI wrote a conversation within the last minute; contents are not read) (AI-50).

### Changed
- Apple's on-device model shows the Apple Intelligence mark instead of the Apple logo (AI-47).

### Fixed
- Apple's on-device model answered almost nothing: earlier turns written into the prompt tripped its guardrails ("unsafe") or made it repeat the question. They now go in as its own conversation, and its instructions say it runs offline and cannot see the calendar, mail, files, web or weather (AI-48).
- User guide, the AI Usage tip and description, and What's new updated; the tour needed no change.

## [1.26.2] - 2026-12-06

### Changed
- Settings › General › AI shows only the chosen service's settings (model; ChatGPT answer mode and account; Gemini account) and a footer about that service (AI-46).

### Fixed
- Gemini: the Antigravity app does not include the agy CLI; without it Settings shows Install Antigravity CLI (opens Google's install page) instead of a disabled Sign in button, and the error says so (AI-45).
- User guide and What's new updated; the tour and the AI module's tip needed no change.

## [1.26.1] - 2026-12-06

### Added
- Pop-ups per module: Settings › Notifications › Pop-ups lists Wingmate's own pop-ups grouped by module (System, AI Usage, Batteries, AI, Claude Code sessions, Music, Calendar, Tray, Tools, Spencer, Wingmate), each Pop up / Quiet / Off. Quiet only lists it in Notifications; a meeting keeps its mark beside the notch; a new track is Pop up or Off. The same choices are in each module's options in Settings › Modules. Settings that were off stay off. Claude's questions and errors always pop up (E-44…E-48).
- Gemini in the AI module through Google's Antigravity CLI (agy), with the signed-in Google account: streaming answers, continuing a chat, models from `agy models`, Think harder, Continue in Terminal, Sign in to Gemini in Settings (AI-40).
- Apple's on-device model in the AI module (macOS 26, Apple Intelligence): free and offline, the last few turns as context, no attachments; a clear message when it is not available (AI-41).
- Settings › General › AI › Services in the AI module: hide the services you don't use; at least one stays (AI-42). Wingmate Help works with Gemini; with Apple it opens the guide (AI-43). AI Usage stays Claude and ChatGPT only (AI-44).

### Changed
- Wingmate alerts became the Pop-ups section; Connected devices moved from Settings › General to Settings › Notifications (E-47).
- User guide, What's new, the AI module's description and first-use tip updated. The tour needed no change.

## [1.26.0] - 2026-12-06

Public release: everything from the 1.25.1 test build, and:

### Fixed
- Window switcher: the first swipe after a pause sometimes did nothing, because "Only covered windows" left no window when the front app covered none; it then lists every window. A short swipe picks the previous app from every window, and a switch that a napping app ignores is retried once after 300 ms (AS-27). What's new updated; user guide and onboarding needed no change.

## [1.25.1] - 2026-12-05

### Fixed
- Space switch: the notch never drew in, because macOS 27 no longer passes the system's Space swipe to Wingmate. It is now recognised from the trackpad touches with the finger count set for Space switching. The notch closes in from both sides in 0.1 s, without blur, and opens from the notch in 0.15 s when the Space switch has finished. Only with the notch closed; it does not keep the app awake (N-39).

### Changed
- The session state beside the usage ring is now a coloured icon. During a deploy a box with a ring fills step by step. Hovering it unfolds the full text to the right, and the session list drops down as before. Nothing animates by itself in the menu bar (CS-31, CS-32).

### Added
- Restart (↻) beside the busiest apps under a memory, swap or disk warning: quits the app and reopens it in the background, which frees its swap (SY-17).
- User guide and What's new updated for all three. The onboarding needed no change.

## [1.25.0] - 2026-12-05

Public release: everything from the 1.24.1–1.24.6 test builds.

## [1.24.6] - 2026-12-05

### Fixed
- Menu bar colour under the titles showed in a strip below the menu bar; it now sits on the menu bar (MB-22).
- The low-battery warning showed an old level (read every 5, on battery 15 minutes); the Mac's own level now updates with every percent (BT-8).
- Spencer: "Your display setup has changed" came up because a remembered layout made for other displays, or one that no longer exists, was restored. Such layouts are now skipped and greyed out, and Update Workspace does not overwrite a layout made for other displays (SL-16). User guide and What's new updated.

## [1.24.5] - 2026-12-05

### Fixed
- After a minute or two of not using the notch, the first swipe down (or hover) opened it late; it now opens at once every time (N-38).
- Menu bar colour on macOS 26 and later: with *Show menu bar background* off (the default there) the colour now lies under the titles, which stay fully white, instead of over them (MB-21).
- A horizontal or Center gradient skips the notch, so its middle colour shows at the notch's edges (MB-21). Help updated.

## [1.24.4] - 2026-12-05

### Changed
- The session state stands right of the usage ring, at the far end (CS-30). User guide and What's new updated.
- Menu bar colour under the titles: the wallpaper's menu bar strip turns black meanwhile, so the titles
  and icons stay fully white over any colour; the original comes back when the colour is off or on quit (MB-20).
  Settings footer, user guide and What's new updated.

## [1.24.3] - 2026-12-05

### Added
- My Day module: today's meetings, what is due today and the weather in three columns. It drops down
  at the first unlock of the day, even when the module is off, and stays until a swipe up (MD-1…MD-8).
  Replaces the morning weather notice and the morning Calendar opening. Module text, tip, tour list,
  user guide and What's new updated; the Home's Today tile belongs to My Day now.
- The current Claude Code session's state (or a deploy's step, "5/7 CI and release build") stands
  beside the usage ring; hovering it lists every session, hovering the ring shows only the usage (CS-27, CS-28).

### Changed
- Right of the notch the tasks counter comes first, the session state and the usage ring last (CS-29).
- Menu bar colour: opacity up to 100% when the menu bar's own background is off; the colour then lies
  under the menu bar's titles (MB-19). User guide updated.

## [1.24.2] - 2026-12-04

### Added
- A two-finger swipe up over a module closes the notch (N-36). Tour and user guide updated.

### Changed
- The notch opens faster, above all with a swipe down: the swipe counts sooner and the module is ready
  before it (N-37).
- Opening the notch with a swipe down is off by default; Close delay moved beside it in Settings › General (N-35).
- Keep Awake: "Until Claude is done" is now "Until session ends" and waits for every AI session, Claude
  Code and Codex alike, also ones started later (KA-18). User guide updated.

## [1.24.1] - 2026-12-04

### Added
- The notch opens with a swipe down: pointing at it only makes it grow a little. Settings › General ›
  Open the notch with a swipe down turns the old hover back on (N-35). Tour and user guide updated.
- Keep Awake: "Until Claude is done" keeps the Mac awake while a Claude session or a deploy runs, and
  turns off three minutes later (KA-17). User guide updated.

### Changed
- Screenshots: the editor in the notch always stays open until you close it (SH-42).
- AI usage ring: a finished deploy gives way to the usage after a minute, and the ring goes after five
  minutes without a working session, also when pinned (CL-24). Usage tip and user guide updated.

### Fixed
- Tasks: the month in a task's details unfolds inside its own box (R-36).

## [1.24.0] - 2026-12-04

Public release: everything from the 1.23.1 test build, and:

### Changed
- Stats: the local IP address and the disk's read and write speeds always show in full; Clean moved
  under them (SY-16).

### Fixed
- Screenshots: the editor in the notch stays open while its colour panel is open, also when a click
  lands in another app; the panel closes with the editor (SH-41). User guide updated.
- Tasks: opening the date or the month in a task's details no longer darkens the panel for a moment (R-35).
- Hover highlights stay inside their own box or pill, e.g. the arrows of a task's time (D-41).

## [1.23.1] - 2026-12-04

### Changed
- Incoming calls ring in the notch's own row: the caller's picture and name on the left, the three
  buttons on the right; only the message field opens below (P-8). User guide updated.
- Terminal: the notch closes as on every other module, also after typing, and on a two-finger swipe
  up (TE-11). Terminal tip and user guide updated.
- Mail's badge no longer lists Gmail's messages when Gmail has a badge of its own (GM-19). User guide
  updated.

### Fixed
- The trackpad's brightness slider works again after Wingmate was started with the lid closed (ES-6).
- Terminal: typing works as soon as it opens, without a click (TE-10).
- Google Chat: after reading a message from the notch, the web app goes back to Home, so new messages
  there are no longer taken as read (GW-36).

## [1.23.0] - 2026-12-04

Public release.

### Fixed
- Calendar: the calendar picker in the block-time form is only as wide as its text, and a long name
  is cut instead of reaching over the edge (K-39).

## [1.22.0] - 2026-12-04

Public release: everything from the 1.21.1–1.21.4 test builds, and:

### Changed
- Calendar: the block-time form always shows its calendar (with the account) as a picker; the one
  picked there becomes the default. In Settings › Calendar it is "Default calendar for blocked time"
  (K-38). User guide updated.
- Smart opening: right after a download the next hover opening is the Tray, before the meeting,
  notifications and the other rules; once per file (SO-12). User guide updated.

### Fixed
- Tasks: the date's month in a task's details always shows the whole month; the first week is no
  longer cut off and can be picked, also when the notch grows around it (R-34).

## [1.21.4] - 2026-12-03

### Added
- Calendar: block time with the + button or by dragging over the day's timeline. The event is added
  as busy to the calendar you pick (Google too, through macOS Calendar), with Undo; overlaps are
  shown (K-32…K-37). The timeline now also shows on empty days. User guide, Calendar tip and module
  text updated.

## [1.21.3] - 2026-12-03

### Added
- AI usage: while a deploy runs, the usage ring next to the notch splits into one part per deploy
  step (done green, current blue and pulsing, waiting grey, failed red, all green when deployed);
  the number stays the usage. It shows during a deploy even below 70% or after the ×, on the ring of
  the AI that runs it, on both rings at once when both deploy (CL-23).
- Deploys of any project with their own steps: `wingmate-deploy start "<title>" [steps…]`,
  `step <n> [name] [--ci]`, `fail`, `done`; GitHub Actions runs per workflow in the `--ci` step;
  Wingmate installs the command in its Application Support folder (CS-24, CS-25).
- Settings › General › AI usage › Track deploys in every project (on by default): installs a
  Claude Code skill that reports any deploy's steps to Wingmate (CS-26). User guide and the
  Sessions tip updated.

### Changed
- AI usage ring: the number is white below 70%, orange from 70%, red from 90% (CL-22).

## [1.21.2] - 2026-12-03

### Fixed
- Calendar: the meeting in progress (or the next one) is at the top of the list again on every
  opening, day change and while the panel grows, not only when the view is first built (K-31).
- Sharp text everywhere, also on 1× (non-Retina) displays: Home tiles have whole-point sizes and
  places, the calendar timeline, badges, module strip, Wings, tray and weather offsets are rounded
  to whole points, event rows are whole points tall so scrolling lands on pixels, and the panel's
  height is whole points (D-40). New `sharpOffset`, `sharpPosition`, `.whole` and `wholePoints()`
  helpers; rule added to `CLAUDE.md`.
- Pinch (or click) on a drop-down opens its module from the first frame: the panel grows straight
  into it, with no glimpse of the previous module under it, on a quicker spring (N-34).
  User guide updated.

## [1.21.1] - 2026-12-03

### Fixed
- A pinch out opens the drop-down's module, badge or tile at the very start of the gesture (N-33).
- Switcher after a long idle time: the previous app is kept awake (one Accessibility question
  every 20 s) and the likely targets are woken as soon as the fingers land, so the first switch
  is as quick as the next ones; the log measures when the window is really in front (AS-26).
  User guide updated.
- Switching between modules of different sizes no longer flashes the panel darker for a moment:
  the black top of the glass designs is sized in points, not as a share of the height (D-39).

## [1.21.0] - 2026-12-02

Public release: everything from the 1.20.1–1.20.2 test builds (CS-16…CS-23, SH-36…SH-40, MB-18),
no code changes. What's new merges the test builds into one 1.21.0 page.

## [1.20.2] - 2026-12-02

### Added
- Screenshots: a sound bar in the notch before a screen or area recording (SH-36): the chosen mode
  floats up from the chooser, under it Mac Sound (S), Microphone (M) and Record (Enter / ⌃⇧S); Esc or a
  click in another app cancels. Microphone permission is asked on first use, without it the button
  opens the privacy settings (SH-39). Speaker and microphone icons beside the recording's dot (SH-38).
  "Ask about sound before recording" setting (SH-40). Help and What's new updated; the onboarding tips
  do not mention recording sound and stay as they are.
- Menu bar colour: Color stops with three knobs in Center, start and end colours solid up to / from
  their knob (MB-18); older settings look the same.

### Changed
- Screen recordings record no sound by default; the Mac's sound was on before (SH-37). A choice on the
  sound bar counts for that recording only.

## [1.20.1] - 2026-12-02

### Added
- Claude Code sessions: a deploy's progress in the session's row (CS-16…CS-23). `scripts/deploy-status.sh`
  writes each release step to `~/Library/Application Support/Wingmate/Deploys/<project>.jsonl`; the row
  shows a Deploying / Deployed / Deploy failed / Deploy stalled? capsule, a seven-part bar and the step,
  in the Sessions tab and the usage ring's drop-down; hover (or the arrow in the tab) lists every step
  with its time and the GitHub Actions runs of the commit (through `gh`, else the public API, once a
  minute). It survives Wingmate's restart, and the new version running finishes the install step.
  The release skill calls the script at each step. Help and What's new updated.

## [1.20.0] - 2026-12-02

Public release: everything from the 1.19.1–1.19.5 test builds (HT-58…HT-94, SZ-36…SZ-44, E-39…E-43,
AK-13…AK-15, GM-18, K-30, AI-39, QT-16…QT-18, BP-29, GW-34, GW-35, P-7, AS-25, MT-14, D-35…D-37),
plus the cursor fix below. What's new merges the test builds into one 1.20.0 page.

### Fixed
- Cursor: with a text field focused, the pointer shows the arrow everywhere outside the field's
  visible area; the text cursor only over the field or while selecting text (D-38).

## [1.19.5] - 2026-12-02

Test build.

### Changed
- Window switcher: the chosen app comes to the front at once through the window server, with no
  80 ms or 50 ms wait; spaces.log shows each step's time (AS-25).
- Marked as read: left alone, the row folds up from the bottom as its three seconds run out (E-43).

### Fixed
- Google Chat: the unread count shows beside the Google Chat tab and on the Unread tile, and the
  badge no longer hides when the Dock shows unread messages the web app's sidebar does not mark (GW-35).
- Teams opened as a Dock web app is found on another Space too, so it is no longer lost (MT-14).
- The cursor over the notch has a single owner: no more switching between the I-beam and the arrow
  over fields, tiles or several displays (D-37).

## [1.19.4] - 2026-12-02

Test build.

### Added
- Incoming calls: the macOS call banner no longer pops up beside the notch's call card; it is kept
  off screen and its buttons still answer (P-7, Settings › General › Hide the macOS call banner).
- Home: the Days tile can be 5×2 and 5×3, listing all the picked day's events (HT-93).

### Changed
- Home: every tile shows its name beside the module's icon; the content no longer repeats it (HT-90).
- Beeper and Google Chat cards: the tick marks the conversation read at once, with an ✕ to undo for
  three seconds (BP-29, GW-34).

### Fixed
- Beeper card tick did nothing visible: it now reads up to the newest message and the card stays
  gone until a new message comes (BP-29).
- Home: the one-row Quick toggles tile holds two rows without a gap under the name (HT-91); the 2×2
  Month fills its tile (HT-92); swiped content stays inside its tile (HT-94).
- The cursor no longer flickers between the I-beam and the arrow over a text field (D-36).
- Notification texts are sharp on 1× external displays: centred pop-ups and panels have even whole
  widths (E-42).

User guide and What's new updated.

## [1.19.3] - 2026-12-02

Test build.

### Added
- Home: Day tile, the Calendar module on a tile: scrolling day strip on top, the day's meetings
  below, at least two in sight (HT-83).
- Home: Top processes tile picks Memory or CPU and quits an app with its ✕ (HT-85); Reminders and
  To-dos tiles tick tasks off, which then fade away (HT-86).

### Changed
- Tools: dragged tiles slide aside at a calmer pace (QT-18).
- Home: 5-hour, Weekly and Limits tiles name their AI (HT-87); the Agenda tile goes on with the next
  days (HT-89); Quick toggles can be 3×2.

### Fixed
- Home: the minus in Arrange is no longer cut off at the top and left edges (HT-82); Quick toggles
  fill their 2×2 and 3×2 tile (HT-84); the two-row Week tile fills its height (HT-88).
- The text cursor turns back into the arrow after leaving a text field (D-35).

User guide and What's new updated.

## [1.19.2] - 2026-12-01

Test build.

### Added
- Shortcuts: right-click a shortcut › Add to Tools puts it among the quick toggles, one at a time; a
  click runs it, it can get a hotkey and be removed with a right-click (AK-13). The Home Shortcuts tile
  can be 1×1 and show one shortcut picked with right-click › Show Shortcut (AK-14).
- Home: Arrange keeps the Home's size, one row taller, and its corner still resizes it (HT-79); the
  Home can be made wider too (HT-80).

### Changed
- Chats: while a reply is typed the notch closes 5 seconds after the pointer leaves it (E-41).
- Calendar: no month name under the 1st when the same month is written on the left (K-30).
- AI: the templates button has no hover highlight, only a brighter icon (AI-39).

### Fixed
- Tools: dragging a quick toggle tile froze the app (QT-17).
- Badges: Mail's badge list shows the unread messages from Mail (GM-18).
- Home: resizing a tile follows the pointer smoothly (HT-81); the Shortcuts tile reads new shortcuts (AK-15).

Shortcuts tip, user guide and What's new updated.

## [1.19.1] - 2026-12-01

Test build.

### Added
- Home: right-click the Home › Add Tiles opens a drawer under it with every tile by module, a search
  field (names, modules, keywords), live previews and size buttons; drag a tile in, click + or
  double-click (HT-60…HT-63). Arrange Home: dashed tiles, a minus to remove, a white corner to resize
  to the nearest allowed size, Done (HT-64…HT-68).
- Home: one tile per function with one to three sizes, each with its own layout (HT-58); old size
  variants are moved over with their size (HT-59). Settings › Modules › Home lists every size and has
  a Size menu (HT-69).
- New tiles: Planner (a small Calendar module, 2×4 and 3×5, HT-73) and AI apps (Claude and ChatGPT
  session and week, HT-75). Upcoming and Today page to the list's tasks with a swipe (HT-76); Files
  shows any folder (HT-77); Devices lists the Mac too (HT-78).
- Calculator: currencies at the MNB's daily rate, the ECB's as fallback: `10 huf to eur`, `€10 in huf`,
  `10 eur` alone in forints; variables keep their currency, sums convert; rate and date in the
  tooltip, orange when offline; Settings › Modules › Calculator › Update now (SZ-36…SZ-44).
- Chats: a swipe down on a chat badge (or a sender in its list) opens that conversation (E-40).

### Fixed
- Chats: an opened conversation makes the notch tall enough for the whole thread with the name on
  top and the reply field at the bottom; a sent reply grows it by its height (E-39).
- Tools: quick toggle tiles follow the pointer in any direction and land under it (QT-16).

Onboarding tips (Home, Calculator), the Home's description, the user guide and What's new updated.

## [1.19.0] - 2026-12-01

Public release: everything from the 1.18.1, 1.18.2 and 1.18.3 test builds (CL-20, CL-21, CQ-9, F-20,
E-38, SC-15, M-27, M-28, FT-19, FT-20, SC-16, M-29, BP-28), with no further code changes.
What's new merges the test builds into one 1.19.0 page.

## [1.18.3] - 2026-12-01

Test build.

### Changed
- Tray: a file dragged out is the file itself, so browsers and web mail (a Gmail attachment) take it
  too; Finder on the same disk moves it out of the tray, elsewhere it is copied (FT-20).
- Beeper: Messenger, WhatsApp, Viber and Instagram show their own colour logo as the network badge (BP-28).

### Fixed
- Quick shortcuts: a quick press opens the module the moment the keys are released (SC-16).
- Notes: its icon is the shape of Apple's Notes icon (band, dotted line, lines), white like the others (M-29).

User guide and What's new updated.

## [1.18.2] - 2026-12-01

Test build.

### Added
- Notifications: on a chat card opened by hover under the notch (Beeper, Google Chat, any app with a
  reply field), a two-finger swipe down puts the typing into the reply field, like a click (E-38).

### Changed
- A module that pinned the notch when opened (its Pin setting with a shortcut, Quick shortcuts, the
  module switcher) releases the pin when you move to another module; a pin set with the lock stays (SC-15).
- The Info module is gone; the version stays in Settings › About and on the Home's Version tile (M-27).

### Fixed
- Notes: an outlined icon like the other modules instead of macOS 27's filled, greyer one (M-28).
- Tray: in the grid the file under the pointer no longer gets a grey box, only its icon grows (FT-19).

User guide, onboarding texts and What's new updated.

## [1.18.1] - 2026-12-01

Test build.

### Changed
- AI usage: the ring beside the notch follows the AI in use (Claude while a Claude Code session works
  or Claude's session grows, ChatGPT while Codex writes its log), and ChatGPT's weekly limit no longer
  stands in for its session. Show at notch pins the AI whose tab is open, Claude and ChatGPT each on
  their own; with both shown, two rings stand side by side and the hover lists both sessions and
  weekly limits (CL-20).
- The usage has no Claude icon left of the notch any more, only its rings; the AI Wings show the
  session counter on the left and the weekly limit on the right, without logo and name (CL-21).
- Claude app and VS Code: questions and approvals from both stay under the notch at the same time, the
  one with buttons on top (CQ-9).

### Fixed
- Focus follows mouse: a window behind the focused one that overlaps it (e.g. VS Code and the Claude
  app on top of each other) no longer takes the keyboard when the pointer rests on it; click to
  switch (F-20).

User guide and What's new updated.

## [1.18.0] - 2026-12-01

Public release.

### Changed
- System: Top processes are sorted by memory by default, and the switch reads Memory | CPU; the Home
  Top processes tile shows the value it is sorted by (SY-15). The user guide and What's new mention it.
- Claude app: when the Claude desktop app's own notification asks for an approval or an answer, it no
  longer passes by as a pop-up: a "Claude needs you" / "Claude asks" line stands under the notch, also
  during a Focus and with the app's notifications off in Wingmate, until the Claude app comes forward
  or it is swiped away (CQ-8). User guide and What's new updated.

### Fixed
- Tasks counter: a ticked task no longer disappears, comes back for a moment and disappears again; it
  fades once and the rows close up. Ticking today's last task moves the list smoothly to the other open
  tasks, or the list folds away without the neighbouring icon's details jumping in (R-33).
- A badge's list under the closed notch was see-through and hard to read in Liquid glass: drop-downs
  under the closed notch keep full glass (the panel opacity is for the open panel), and the glass is no
  longer left hidden after the window switcher closed (B-20).

## [1.17.0] - 2026-12-01

Public release: everything from the 1.16.1 test build, plus the fix below.

### Fixed
- AI usage: when Claude Code's sign-in token expired (Claude Code not used for a while), the Usage tab
  only said "token expired". Wingmate now renews Claude Code's sign-in itself with its refresh token and
  writes the renewed token back to Claude Code's keychain item (only the token fields change), so Claude
  Code goes on with it too. A token the server refuses before its expiry is renewed at once. Only when
  the renewal is refused (Claude Code signed out) does the tab say so, with Sign in (adds the account in
  Wingmate) and Refresh (CL-19). The user guide, the AI usage accounts note and What's new describe it.

## [1.16.1] - 2026-12-01

### Changed
- Badges beside the notch: when they do not fit on the left, the left icons (meeting, Claude, recording…)
  make room first; if the badges still do not fit, those nearest the notch stay and the far-left ones go
  behind the "‹ +N" (it was the other way round). Hovering shows everything again; dragging a badge
  puts it in the right place with some hidden (B-19).
- Spencer: a minute after login Wingmate reads the connected displays again and switches to their
  layout (with the usual countdown) even if nothing changed since launch (SL-15).
- The user guide and What's new describe these.

### Fixed
- Spencer: after starting the Mac with only the MacBook's display, the setup was not recognised and every
  layout in the menu was greyed out. Displays are now read from the window server's active list, a setup
  whose display IDs are not ready yet is read again, and the Layouts menu is never all grey (SL-14).

## [1.16.0] - 2026-12-01

Public release: everything from the 1.15.1 test build, plus the changes below.

### Added
- Clipboard: saved items can be named (cursor icon or right-click › Name…); the name shows thin and
  faint above the item, in the ⌥V picker too, and search finds it (CB-10).
- Notes: All iCloud (All <account>) on top of the folder menu lists every note, newest first, and is
  picked once on this update (J-14).
- Pomodoro: an × on its page and in the hover controls beside the notch stops it for good (TM-25).
- Google Chat: a followed thread's notification shows its chat's or group's name (GW-33).
- The Clipboard, Notes, Tools and Calendar tips, the user guide and What's new describe these.

### Changed
- Design picker: equal segments from edge to edge, no gap on the left, ready for more designs (D-34).
- AI usage above 90 %: plain red again, no capsule or rim; on a red or orange glass a much lighter red (CL-18).
- Calendar: no line where a month starts; the full calendar button sits in the Calendar | Weather tab row (K-29).
- Beeper: the bell is a plain icon with the usual hover; Messenger, WhatsApp and Viber show only their
  mark, no frame (Viber gets its own); the quick reactions sit in a faint capsule (BP-24…BP-26).
- Stopwatch and pomodoro Start are the Join blue (TM-24).
- Tray: the full name on hover has a faint hairline and a softer shadow (FT-17).
- Beeper: a message's Reply and React icons turn a step lighter under the mouse (BP-27).
- Tray: no highlight behind a hovered file, its icon just grows a little more; the full name sits on a
  lighter frosted card instead of a dark box (FT-18).

### Fixed
- Calendar: a picked weekend day stays red, brightening like today's blue, instead of turning white (K-28).
- Beeper: the open chat list's text is sharp again (BP-23).

## [1.15.0] - 2026-11-30

Public release: everything from the 1.14.1…1.14.5 test builds, plus two fixes.

### Added
- Wingmate Help answers get Open buttons for the settings page or module they name; a
  "‹ Wingmate Help" chip there leads back to the conversation (AI-37, AI-38). User guide updated.
- The Sessions tab shows each Claude Code session's name beside the project (CS-15).
- The screenshot editor opens with the tool used last (SH-34).
- Own accent colour for the notch's glass: Settings › Appearance › Accent colour, a colour field and
  R, G, B sliders, Reset to Default goes back to the macOS accent (D-17g). User guide and What's new
  describe it.
- Calculator block sums (SZ-19…SZ-33): lines in a row get a green Σ on the empty line below them
  (at least two results; variable definitions, text and blocks with a total line left out); chained
  lines (+20, *1,27, +10%) go on from the result above and the block shows its end result (= 345);
  ans / _ is the previous result; units add up in the first one's unit; a text first line names the
  block's sum as a variable; // comments; the Σ copies on click, its tooltip shows average, min,
  max and count, Option-click switches to the average; Copy All adds "Σ = …"; the selection's sum,
  average and count and the grand total show in the status bar (and under the notch calculator);
  the Wings show the caret's block sum; Settings › Modules › Calculator › Auto-sum blocks.
- Screenshot editor (SH-17…SH-25): More Colours… (system colour panel with opacity and picker,
  last five custom colours kept); Blur tool (pixelated, noised and blurred, baked in for good);
  Redact (on-device text recognition blurs e-mails, phone and card numbers, IBANs, IPs and tokens,
  one undo); Magnifier (2× round loupe); Settings › Screenshots › Open editor in a window: a movable,
  resizable window per shot, place and size remembered, asks before discarding changes.
- The Calculator and Screenshots first-use tips, the user guide and What's new describe them.

### Changed
- A task's details grow the notch only as wide and tall as the fields need (R-32).
- Accent colour: a Hex field instead of the R, G, B sliders; the colour dot no longer moves with the
  text (D-17h). A very light accent is dimmed in the glass so white text stays readable (D-17i).
- In the notch the screenshot editor is only as large as the shot, at least as wide as its toolbar (SH-35).
- Every Join button is the same blue capsule with a filled camera (K-27).
- A task's "i" opens its details in the whole notch, which grows larger, instead of a card over the
  module; it shrinks back after Done or Cancel (R-31).
- The screenshot editor's colour button is a plain filled circle (SH-30); Return on the colour panel
  keeps the colour and closes it (SH-33).
- The closed notch never covers the menu bar on either side: the right side is measured too, and a
  side that does not fit folds to a short white line that opens on hover (B-18). User guide and What's
  new describe it.
- The screenshot editor's window looks like the macOS one: the toolbar is its title bar with the shot
  below, no traffic lights, always dark, smooth rounded corners; drag the bar to move it (SH-28).
- The colour button is a ring in the chosen colour inside a thin rainbow; its menu shows a swatch for
  each colour (SH-29).
- One natural leaf green for every green button (Join, Tools Start, Answer), dark enough for the
  white text on it (D-32).
- The session ring's hover beside the notch also shows the weekly limit; in Wings mode the unfolded
  text ends with "Week 34%" (CL-16). The ring and its X still follow the session.
- Calculator block sums no longer carry a Σ (SZ-35).
- The screenshot pop-up says "click to edit"; the user guide and What's new describe it.
- Calculator results are a lighter accent colour on the glass designs, so they no longer vanish
  in the accent-tinted glass (SZ-34).

### Fixed
- Settings › Appearance and the tour: the Design picker uses small segments, so all four designs
  fit and Black is no longer cut off (D-33).
- AI usage above 90 %: the percentage is a lighter red on a dark capsule with a red rim (usage
  module, session hover, Home tile), so it stands out with any accent colour; bars and rings use the
  same red (CL-17).
- The lower of two notifications under the notch opens with a swipe down; the swipe works wherever
  the pop-up is drawn, also when it is widened and moved with the row beside the notch (E-37).
- Screenshot editor: undo and redo (arrows, ⌘Z, ⇧⌘Z) work, a crop included; they stayed disabled
  (SH-31). The editor window has no empty band above its toolbar (SH-32).
- The first swipe after a long idle time switches and drops down at once: no App Nap while swipes are
  on, the window list gets ready when the fingers land, previews are taken together and the last
  ones show at once; the log notes slow gestures (AS-24).
- Checking off the last task in the counter's drop-down no longer shrinks the list from under the
  pointer and closes it (R-30).
- Pomodoro ring is no longer cut off at the top in the default module size (TM-23).
- Calculator sum in the middle of the text sat one line gap lower and ran onto the next line (SZ-35).
- The shot just made under the notch opens the editor on a click or a swipe down, in the notch or in
  its window; hover and swipes work over the whole pop-up, not only its top strip; a swipe up puts it
  away, in Wings mode too (SH-26, SH-27).

User guide (HELP.md), first-use tips and What's new describe these; the What's new entries of the
test builds are merged into one 1.15.0 entry.

## [1.14.0] - 2026-11-30

Public release: everything from the 1.13.1…1.13.9 test builds.

### Added
- Wingmate Help (AI-21…AI-36): an "i" at the right of the AI header (unfolds to the left on hover
  with "Ask how Wingmate works"; blue while the help shows, a second click goes back to a new chat)
  and a filled "i" before Settings in the top row (hideable in Settings › Appearance) open a help
  chat that answers how Wingmate works from a bundled user guide (`docs/HELP.md`), with the chosen
  service and model; no tools, no user settings, an empty folder, no Terminal hand-over. Help chats
  show ⓘ in the list.
- Help without AI: Browse the guide shows the user guide by sections with a search field, on the
  Mac only; it opens by itself when neither Claude Code nor Codex is installed, and Search the
  guide under a failed help answer searches it for the question (AI-29…AI-31).
- Settings › General › Backup: Export Settings… saves the settings to a JSON file (sign-ins, keys,
  chats, clipboard and tray never; the Notes draft with Include notes), Import Settings… replaces
  them after a backup and restarts Wingmate, Restore previous settings brings the backup back (BI-1…BI-8).
- Keep Awake: beside the notch its hover row has a Restart button before Stop when it has an end;
  it starts the same length over from now (KA-16).

### Changed
- "Claude finished" goes by itself as soon as you type a new prompt into the same session; a
  prompt in another session leaves it (CN-19). Swiped down it shows the session's AI-given name and
  the first three lines of Claude's last answer; "ChatGPT finished" shows the answer's first lines
  (CN-20). The rows unfold from the bottom of the notch and fold away there (CN-18).
- Jumping to a module that is not beside the current one cross-fades instead of sliding;
  neighbours and swipes still slide (S-8).
- Every tab picker changes its content like the Notifications' tabs (D-29).
- Hover follows the button's own shape; the module icons' hover no longer touches the selected
  icon, the buttons right of the notch likewise (D-15k, M-26).
- The trackpad only taps for gestures made on it; a mouse, a Magic Mouse or a shortcut leave it
  still (H-9).
- Calendar: today is in the middle of the day strip every time you come back to the Calendar; the
  picked day is 21 pt, its neighbours 19 pt, the rest 17 pt; Join is a calmer, darker green
  (K-22…K-26).

### Fixed
- The window switcher reacts at once after a long idle time (AS-23).
- Every drop-down beside the notch opens as quickly as a badge's list, its shadow with it (B-16, B-17).
- Pill style: the ⌃Space bar (and the screenshot modes) no longer cuts off its end buttons, and the
  AI usage ring stays inside the pill (D-30, D-31).
- Opening and closing the notch quickly no longer leaves an empty grey module (N-32).
- Switching to a smaller module no longer leaves a gap in the buttons right of the notch (TS-3).
- "Claude finished" opens on a swipe down after one long task too (CN-17).

## [1.13.0] - 2026-11-29

Public release, straight from these changes (approved by the owner without a test build).

### Added
- Quick toggles: every control right of the notch is a tile too (QT-13): Focus Follows Mouse,
  Keyboard Lock, Pin the Notch, iPad Display, Spencer Layouts (when installed), Cleaner, Focus and
  Settings. iPad, Spencer and Focus drop down their own menu under the tile (QT-14). They have no
  global shortcut. Onboarding: the Tools text and the settings footer mention them.
- Module icons left of the notch get the same grey hover highlight as the buttons on the right (M-25).

### Changed
- An opened "Claude / ChatGPT finished" notice goes away with one swipe up instead of folding first (CN-16).
- AI input: "Here comes the prompt" stays until something is typed, no blue focus ring (AI-19).

### Fixed
- AI opened again right after its shortcut closed it: the whole module was grey, the glass window
  ended up above the panel (AI-20).

## [1.12.0] - 2026-11-29

Public release: everything from the 1.11.1 test build, plus the Keep Awake changes below.

### Added
- Keep Awake button in the top row (KA-1…KA-12): a cup before the Focus button; a click keeps the
  Mac awake for the last length (1 hour the first time), right-click or a long press offers
  30 min, 1 hour, 2 hours, Custom… (1 minute to 24 hours, the last one offered again), Until a
  timer ends and Indefinitely, plus +30 min and Turn Off while on. The time left shows in the
  tooltip, under the tile and beside the cup at the closed notch. New *Settings › Tools › Keep
  Awake*: show the button, keep the display awake too (on), beside the notch, turn off on battery
  below 20% (5–50%). It turns itself off by the clock (also checked after a wake) or the battery,
  with a HUD announcement (new HA-3 switch). Quit releases it. Onboarding: the last tour step
  mentions the cup.

### Changed
- Keep Awake always holds a system-sleep assertion, the display one only with its setting (KA-6);
  the 15 min length is now 30 min, and a plain click on the tile or the shortcut uses the last
  length instead of Indefinitely (QT-3, KA-2, KA-3).
- Keep Awake button: a click drops down the lengths (and Turn Off while on) instead of turning it
  on at once; the long press is gone, right-click still works (KA-13). Its cup is always filled,
  grey while off like the other top-row icons (KA-14). Hovering the cup beside the closed notch
  shows a Stop button and no arrow (KA-15). Onboarding: the last tour step and the Settings footer
  say so.

## [1.11.0] - 2026-11-29

Public release: everything from the 1.10.1…1.10.12 test builds, plus the fixes below.

### Added
- Shortcuts module (AK-1…AK-12): the Shortcuts app's shortcuts as coloured tiles, run with a
  click in the background (spinner, tick, error on hover); search field focused on opening
  (Return runs the first), folder picker, Recent row and last-run time, right-click *Edit in
  Shortcuts* / *Pin to top* / *Hide* (eye button shows the hidden), text output in a strip with
  Copy, file output into the Tray, + opens a new shortcut in the Shortcuts app. Home tile
  *Shortcuts* (pinned or recent). New tour text (Work group) and first-use tip.
- "ChatGPT finished" opens on a swipe down with its task and answer too (CN-11, CN-12): the
  Codex Stop hook now hands Wingmate its input file; the old hook updates itself at launch.
- The task drop-down also works in Wings mode, under the notch (CN-13); a finished notice with
  nothing to tell gives a small bounce instead (CN-14).
- Module chains (SC-5…SC-9): several modules can share one global shortcut, in press order. While
  the modifiers are held each press steps to the next module (round and round); on the closed
  notch a bar of the modules shows the chosen one and letting go opens it (Esc cancels), on a
  panel showing another module the panel switches at once. Settings › Modules asks *Replace* or
  *Add as 2nd press* when a combination is taken and has a *Press* menu (1st, 2nd…) for chain
  members. The tour (OB-19) and What's new mention it. The screenshot chooser and the chain bar
  share one view (`NotchChooserBar`).
- Small notifications (DS-6): a two-finger swipe up (flick up on a Magic Mouse) over a new
  notification, Beeper message or screenshot under the notch puts it away.
- "Claude finished" (CN-10): a two-finger swipe down shows the task (the session's last prompt) and
  the first line of the answer under it; a swipe up folds it, another one puts the notice away.
- Focus picker in the top row, next to Settings: every macOS Focus; clicking one drops down
  *For 1 hour*, *For 2 hours*, *Until tomorrow morning* (7:00). The active Focus's icon stands
  beside the closed notch; hovering it shows the time left and *Turn off*. Switching runs the
  Shortcuts chosen in *Settings › General › Focus*, since macOS lets no app switch a Focus; the
  end is Wingmate's own timer (FC-1…FC-4).
- *Open drop-downs with a swipe down* (Settings › General, off by default): the tasks, badges, AI
  ring and other items beside the closed notch no longer open on hover, only with a two-finger
  swipe down (a flick on a Magic Mouse); a swipe up closes them (DS-1…DS-3).
- Trackpad edge sliders (Settings › General › Trackpad, off by default): left edge volume, right
  edge display brightness, top edge keyboard backlight, shown in the HUD with Apple's keyboard
  light icon. *macOS steps* (16, a haptic tap each) or *1% steps* (precise, no haptics) (ES-1…ES-5).

### Changed
- Resize corner: the ↺ button sits inside the corner arc's quarter circle, a small gap from the
  arc, and its hover highlight is round like the button (RS-8). The tour's Resize row is unchanged.
- Smart opening: a device notice (e.g. a Bluetooth device reconnecting) opens the System module
  only once; a module the smart opening chose is not remembered, so the next opening without a rule
  shows the module you picked last (SO-11).
- Quick shortcuts (SC-10…SC-14): the module chain now has its own section in Settings › Modules,
  beside the modules' own shortcuts: an on/off switch, the combination (⌃Space by default) and the
  modules that are on, ticked and dragged into press order (1st, 2nd…). A module's Pin also works
  when opened this way. Module shortcuts are exclusive again (*Replace* / *Cancel*, SC-8); a
  v1.10.10 chain moves into Quick shortcuts on first launch. The tour (OB-19) and What's new
  mention it.
- Screen sharing (N-31): while a meeting (browser, Zoom, Teams) shares the screen, the notch keeps
  showing badges, the task counter, overdue tasks, indicators and notifications to you; all of
  Wingmate's windows stay left out of the shared picture (N-21c). `spaces.log` notes how many
  Wingmate windows the share can still see (0 is right). The tour and What's new still wait.
- Home tiles (HT-57): no tooltip on hover over the tiles and their buttons.
- Onboarding (OB-38): the Welcome step no longer lists the three gestures (later steps show them);
  the grey descriptions under the row titles are as large as the titles.
- Spencer (SL-13): only the layouts made for the displays connected now can be chosen, the others
  are greyed: the one made for exactly these displays (the built-in may be extra for a layout saved
  with the lid closed) or the one remembered for this display setup. A layout remembered for another
  setup stays greyed elsewhere, so *MacBook* (saved by Spencer with the iPad) is greyed beside the
  iPad. When nothing fits, the SL-12 rule applies. Automatic switching picks only a fitting layout.
  What's new entry added.
- Swipe drop-downs (DS-5): the setting is now *Open notifications with a swipe down* and only the
  small notifications under the notch wait for a swipe; the tasks, badges, AI ring and the other
  items beside the notch open on hover again.
- Module icons in the top row (M-24): when they do not fit, a two-finger swipe scrolls the row like
  the buttons on the right; the swipe no longer switches modules. The current module's icon scrolls
  into view by itself. Onboarding's "Click an icon" step says so.
- Focus list (FC-12): every Focus's icon sits in a round badge; the Focus that is on has it in its
  colour with a white symbol, the others grey, as in Control Center.
- Buttons right of the notch (TS-2): no tooltip naming the function on hover.
- Cleaner (TT-32, TT-33): its top-row button rests as grey as the others; *‹ Stats* only shows when
  the Cleaner was opened from the Stats' Disk card. The Stats tip says so.
- Focus list (FC-10): a Focus's lengths drop down under it with an animation and fold back up the
  same way when the Focus is clicked again (no animation with Reduce motion).
- Focus list (FC-9): every row (Focuses, lengths, Turn off, Focus Settings…) highlights with a faint
  grey instead of the strong blue.
- Focus lengths (FC-5): clicking a Focus drops its lengths down under it in the same list, as in
  Control Center, instead of a new menu. Closing the list without a length turns the opened Focus on
  until it is turned off.
- Focus button (FC-8): it moves like the other buttons beside the notch (⌘-drag, or the list in the
  settings); only Settings stays at the end of a scrolling row. Tour text updated.
- Timed pop-ups (E-36): notifications, device and screenshot pop-ups and timed notices stay while the
  pointer is on them, and go at the earliest 3 s after it left.
- Focus picker (FC-1…FC-3): switches through macOS's Control Center instead of Shortcuts, so no setup
  is needed and the "set a Shortcut" rows are gone. The list is exactly Control Center's Focuses, in
  its order, with their coloured icons; a click drops down Control Center's lengths (For 1 hour,
  Until this evening / tomorrow morning, Until the end of this event, Until I turn it off). macOS
  ends the length itself; the time left comes from Control Center. The Focus Shortcuts settings are
  removed; the tour text is updated.
- Swipe drop-downs (DS-4): with the setting on, the small notifications under the notch (new
  notification, Beeper message, the screenshot pop-up) no longer open on hover; a swipe down opens the
  card or the screenshot editor. Also in Wings mode. Badges and indicators are unchanged.
- The buttons right of the notch scroll sideways when they don't fit; Focus and Settings stay at
  the right end (TS-1).
- Onboarding: the last tour step mentions the Focus button.

### Fixed
- "Claude finished" now shows its task on a swipe down in long sessions too: the last prompt was
  looked for only in the transcript's last 400 KB, and a long task's tool output pushes it further
  back; the editor's tagged blocks (selection, opened file) are left out of it (CN-15).
- Quick toggles (QT-12): Empty Trash did not empty (Finder's own confirmation cancelled it, -128);
  Finder's warning is off while it empties and restored afterwards.
- Spencer (SL-12): layouts are greyed only when none of their displays is connected, so the current
  one and the ones you can restore are no longer greyed out.
- AI usage drop-down (CS-14): moving from an opened session row to a shorter one no longer shrinks
  the drop-down away from the pointer and closes it; it keeps its height until it closes.
- Focus list (FC-11): the highlight also follows a quick pointer, checked every frame.
- Focus list (FC-10): the row under the pointer highlights the moment the pointer reaches it. Each
  row follows the pointer itself and switches a highlight layer on screen at once, instead of waiting
  for the menu's late highlight and a redraw; only one row is highlighted at a time.
- Focus list (FC-9): a highlighted Focus row showed a filled rectangle where its chevron should be;
  the chevron and the tick are now tinted through their own symbol palette.
- Focus list (FC-9): the highlight follows the pointer at once (it follows the menu's own highlight
  instead of a slow tracking area).
- Focus (FC-7): picking a Focus really switches it again. Wingmate handed the keyboard back to the
  app in front while Control Center was open, and that app switch closed Control Center halfway
  ("Control Center switch failed" in `focus.log`). The keyboard now goes back first, and no app
  switch happens (focus follows the mouse included) while the switch runs.
- Focus list icons (FC-6): the Focus rows are drawn by Wingmate, so every Focus shows its coloured
  icon (the menu dropped the images before).
- Focus (FC-3): Control Center no longer flashes open when a Focus is picked, turned on or off, or
  when the list is read: Wingmate moves its window off the screen the moment it opens, and closes it
  with its menu bar item if Escape does not.
- Focus icon beside the notch (FC-4): with *Open drop-downs with a swipe down* on, hovering it still
  drops down the name, time left and *Turn off*; a click on the icon turns the Focus off. Tour text
  updated.
- Focus icons (FC-1): a symbol named by the Focus files that other apps cannot draw is replaced by
  one matching the Focus, so every Focus has an icon in the list, on the button and beside the notch.
  The file's symbol names go to `focus.log`.

## [1.10.0] - 2026-11-28

Public release: everything from the 1.9.1…1.9.5 test builds. Dynotch is now called **Wingmate**.

### Changed
- The app is called **Wingmate** everywhere (formerly Dynotch): app and bundle
  (`com.peterkereki.Wingmate`), `wingmate://` links, log and Application Support folders, keychain
  items, hooks, release files, GitHub repository, Homebrew cask, docs and the whole history (RN-1).
  Onboarding and tips already used the app name only through the shared texts, so they changed
  with it.
- Updates: a release may carry the app under its new name (`Wingmate-X.Y.Z.zip` with
  `Wingmate.app`). It is accepted when it has the same certificate, goes beside the old bundle in
  the Applications folder, and the old bundle is removed only once the new one is in place; if
  anything fails, the old app starts again. *Launch at login* is remembered for the new app
  (U-11, U-12).

### Added
- One-time takeover at the first launch: settings, folders (Application Support, logs, web
  sign-ins and cookies, the Claude chat history), the added Claude accounts in the keychain,
  the Claude Code and Codex hooks and *Launch at login* come over from the old name; folders whose
  new name already exists are merged in, the old item winning where both have one; the old app
  goes to the Bin. macOS permissions have to be granted again (RN-2…RN-8).
- Rename bridge: every release also carries `Dynotch-X.Y.Z.zip`, a small app under the old name
  that updaters up to 1.9.1 accept. It installs the Wingmate of the same release, keeps *Launch at
  login*, clears the old "Dynotch" rows in System Settings › Privacy and quits (RN-8…RN-10).
- One-time "Dynotch is now Wingmate" window after the takeover: what happened, the permissions to
  grant again with their buttons, and what macOS may still ask (RN-11).
- Homebrew: the new tap `Kera77/homebrew-wingmate`; the old tap's `dynotch` cask points there
  (`tap_migrations.json`, `cask_renames.json`), so `brew upgrade` moves existing installs (RN-12).
- Switcher: with *Only covered windows* on, a new *Covered by* choice: *Focused app* (default) lists
  only the windows under the app you work in, *Any window* keeps the old behaviour (AS-22).

### Security
- Logs show the home folder as `~`, and the notification log's `site=` field only shows web hosts,
  never an account name or file name (C-7b).
- CI and preflight workflows run with a read-only token; GitHub secret scanning, push protection
  and Dependabot security updates are on.

## [1.9.0] - 2026-11-27

Public release: everything from the 1.8.1…1.8.9 test builds, plus a new Cleaner icon.

### Added
- A two-finger swipe up on the overdue task row under the closed notch hides it for 30 minutes;
  then it comes back while the task is still overdue (R-29).
- Cleaner: the disk bar splits the old "Other" into System, App data and Files, with a hover help
  on every part (TT-24).
- Hovering a Claude Code session in the usage ring's drop-down opens it: the task, the step
  running now and the answer, each labelled (CS-13).
- An overdue task stays under the closed notch in one thin row (the oldest one, "+N" for the
  rest) until completed or dismissed; hovering it drops the tasks counter's list down, where an
  overdue task also has Later (back in an hour) and X (R-26, R-28).
- The tasks counter turns orange an hour before a timed task is due and red while a task is overdue
  (R-27).
- Claude Code sessions show the step they run ("Editing NotchView.swift"), the first line of the
  answer once finished, or the task, read from the session's transcript; at the usage ring with
  the app's icon (CS-11, CS-12).
- Cleaner: a disk bar under the header (apps, caches, leftovers, other, free) (TT-18); an app's
  details slide in from the right as a second column with Quit, Uninstall and its files (TT-19);
  when each app was last opened, and sorting by it (TT-20); a Large files tab with files over
  500 MB in Downloads, Desktop, Documents, Movies and Containers (TT-21).
- Following Claude Code sessions at the AI ring can be turned off in Settings › General › AI usage:
  the sessions in the ring's hover and the drop-down for a new session separately (CS-8).
  Onboarding tip of AI Usage updated.
- The AI usage ring's hover also lists the running Claude Code sessions (project, state, how long;
  up to four, then "+N more"), in Wings mode too (CS-6).
- A new Claude Code session drops the usage and the sessions down under the notch by itself, even
  below 70 %; its X closes it until the next session, and it goes by itself 10 minutes after no
  session runs and nothing happened (CS-7). Onboarding tip of AI Usage, What's new and test list for 1.8.3 updated.
- Cleaner module (TT-1…TT-7): Leftovers lists files of removed apps in `~/Library` (named by an app
  identifier, no app of that vendor on the Mac, never `com.apple.*`), Caches lists app, developer
  (DerivedData, Homebrew, npm, pip) and log caches by size, Apps removes an app with its files
  (Quit first if it runs). Everything goes to the Trash after a confirmation; "Freed …" afterwards.
  Full Disk Access hint, `cleaner.log` with counts only. Home tile, Wings text, onboarding module
  text and first-use tip, What's new and test list for 1.8.2.
- AI › Sessions tab (new module, merged into AI): every Claude Code session in Terminal, VS Code or
  the Claude app, newest on top, with its state (Working, Asks, Needs you, Background task,
  Finished, Ready), how long and the prompt's first line; a click brings its window forward,
  right-click Remove, Clear finished. A Sessions Home tile; Wings text. Fed by new `SessionStart`,
  `UserPromptSubmit`, `Stop`, `SessionEnd` hooks installed with "Tell me when Claude Code asks a
  question" (CS-1…CS-5). The module has a tour description and a first-use tip.
- Answers from the notch: while you are in another app, Claude Code's single question shows its
  options (up to 4) as buttons, and a permission request shows the command with Allow and Deny.
  The hooks wait up to 120 s for the answer; the X, the app coming forward or a timeout lets
  Claude Code ask as usual. With buttons, hovering no longer brings the app forward. New
  `PermissionRequest` hook; `claude-hook.log` notes the kind of answer only (CQ-5…CQ-7).
- Test list for test builds: Settings › Testing shows the version's checklist (Works / Broken, a
  note), Copy report puts it on the clipboard with the last 40 lines of each broken item's log;
  a "Test 1.x.y" notice after What's new opens it. The release skill writes the list into
  `TestPlan` (TL-1…TL-4).

### Changed
- New Cleaner icon everywhere: a filled drive with a small sparkle, matching the other filled
  icons of the top row (TT-31).
- Cleaner: Free always stands last, on the right of the disk bar and its labels (TT-28).
- Cleaner: buttons grow a little on hover instead of the grey highlight (TT-30).
- Cleaner: the disk bar and its labels always run from the largest part to the smallest; labels
  wrap when narrow (TT-23).
- Cleaner: every app row ends in size, arrow and two equal circles, green Open (blue X Quit while
  it runs) and a red bin; a click grows the circle over the other into its labelled button, a
  second click does it. Uninstalling a running app quits it first (TT-25). The app details have
  the same circles; the bin asks in the footer, then quits the app and removes it (TT-26).
- The clean beside the closed notch is a ring like the others: a blue arc with sparkles, then a
  green filled ring with a tick (TT-27).
- Onboarding: the Stats, tasks and sessions tips mention the round buttons, the swipe up and the session hover.
- Cleaner: Uninstall in an app's row asks once in the row and moves the app with all its files to
  the Trash without opening it; a running app has a blue Quit there instead, which quits without
  asking (TT-16, TT-17). Its text is the app's usual size (TT-22).
- The Cleaner is no longer a module of its own: Clean on the Stats' Disk card opens it in place of
  the Stats, with ‹ Stats and a pinch to go back (TT-8). It can also be opened from a Cleaner
  button in the top row (off by default, Settings › General) and from Clean on the Home's Disk and
  Cleaner tiles (TT-9, TT-10). A Cleaner tile placed before has to be added again.
- The Cleaner's tick marks are round (TT-11). While it cleans (moving to the Trash, now off the main
  thread, and the scan after it) the whole Cleaner is covered and can't be clicked (TT-12).
- Closing the notch while it cleans shows the same spinner right of the notch, then a green tick;
  hovering it opens the Cleaner again (TT-13).
- In an app of the Apps tab, a two-finger sideways swipe goes back to the app list instead of
  switching modules (TT-14).
- Opening the month in a task's details scrolls it fully into view (R-25).
- Onboarding: the Cleaner's own module text and tip are gone; the Stats' text and tip mention
  Clean on the Disk card (TT-15).
- A task's date and time in its details are set inside the notch in Wingmate's style: quick
  choices (Today, Tomorrow, Next week; 9:00, 12:00, 18:00), a small month that opens from the
  chosen day, hour : minute with arrows (5-minute steps); Repeat, Early Reminder, List and
  Priority are soft capsules with the same menus (R-24).
- The usage dropped down for a new Claude Code session goes by itself after about 6 seconds (it
  stays while hovered) and can be flicked up like other notices (CS-7b).
- A Beeper chat clicked in the Beeper badge's hover list opens on the Chats tab with its card open
  and ready to type (BP-22).

### Fixed
- Cleaner: a circle opened in an app's details folds back when the details close, instead of
  staying open in the list (TT-29).
- A Claude Code session in the usage ring's drop-down can be clicked: it brings its app forward
  (CS-10).
- The 1×2 Month tile fits its tile like the Ask tile: the month's name beside a grid sized to the
  tile (HT-56).
- Onboarding: the Tasks, Sessions and Stats tips mention the overdue row, what a session is doing,
  clicking a session at the usage ring, Uninstall in the Cleaner's rows and large files.
- The notch no longer closes while a pop-up opened from it (a popover, a date picker's calendar)
  reaches outside it (R-23).
- Claude Code sessions in every app are listed (Claude app, VS Code, Cursor, terminals), not only the
  ones that sent a hook event since Wingmate started: running `claude` processes are found with
  the app they run in and show as Ready until their first hook event (CS-9). A helper's app ID
  (e.g. the Claude app's built-in Claude Code) counts as its app, so the icon and click are right.
- With two notices under the notch, the lower (earlier) one has its own X as well (E-35).
- After sending from a chat card the reply field empties at once instead of selecting the sent
  text, the notch no longer jumps, and the card under the notch keeps its size while the messages
  slide up (E-34).
- Beeper and Google Chat cards no longer vanish a few seconds after clicking into their reply
  field: the card stays until it is closed, another card opens or the notch closes, shows what I
  sent as my own message and takes more messages; a card opened from the notch no longer closes
  after a reply (E-32).
- Chat cards show messages as bubbles: the others' on the left, mine on the right, sliding in from
  their side (E-33).
- Notifications (with their second row) and device notices open only as wide as the closed notch
  when their content fits, and only as much wider as needed (E-31).

### Removed
- The test list of test builds: no Settings › Testing page, no "Test 1.x.y" notice, and the
  `TestPlan` code is gone (TL-5). Onboarding is unaffected.

## [1.8.0] - 2026-11-26

Public release: everything from the 1.7.3…1.7.10 test builds.

### Added
- Spencer button beside the notch (shown while Spencer is installed): its menu lists Spencer's
  layouts; picking one restores it and remembers it for the connected displays. Switch
  automatically (on by default): when the displays change (iPad, two monitors…), a notice under the
  notch says which layout comes, with a Cancel pill whose rim runs out anticlockwise in 10 s; then
  the layout is restored through Spencer's command line tool. Update current layout, Open Spencer.
  `spencer.log` (SL-1…SL-6). The tour's last step mentions the button.
- Appearance › Black notifications under the notch: notifications and device notices stay plain
  black whatever the design (D-28).
- A system warning's drop-down beside the notch (low memory, swap, full disk, heat) lists the five
  apps using the most, by memory (by CPU for heat), each with an X that turns into Quit (SY-14).
- Pinching a panel that opened from a drop-down or badge beside the notch brings that drop-down
  back (e.g. the small task list), held until the pointer moves (N-29).
- Calculator › Notepad tile (2×2): the module's notepad on the Home, type, see results, click to
  copy (HT-47). The Home tip and description mention it.
- Join button for online meetings on the Days tile (HT-46).
- Middle at slider for the Center menu bar gradient (MB-17): sets where the middle colour stands
  (10–90 %); the bar shows the gradient, small marks at the thirds and the half pull the knob onto
  them with a light tap.
- Black over glass design (D-24): the top row is black, the glass starts under it at a sharp line
  with a one-pixel light edge and a short soft shadow. Pickable in Settings › Appearance and in the
  tour's look step.
- Two notifications under the notch (E-28): a new sender's notification goes on top, the earlier
  one stays in a compact row under it with its own time; at most two rows. A sticky notice (Claude
  finished, download, What's new) stands in that row instead of hiding under the notification.
  Hovering a row opens that row's card. The tour's notifications line mentions it.
- Microsoft Teams (web) badge (B-15): Settings › Badges lists it first; counted from the Teams
  tab's "(N)" title or the unread chats; a click brings the Teams tab forward.
- Pinch out (N-28): spreading two fingers opens what the pointer is on, like a click: a drop-down
  beside the closed notch opens its module, a badge its notifications, a peek its card, a Home tile
  its module. Pinching in goes back (N-27, HT-40); one gesture moves only one way. The Home tip and
  the tour's badge line mention it.
- Microsoft Teams from the web Teams, without an API (MT-1…MT-12): Teams kept in a browser window of
  its own is read through Accessibility. A Teams tab under Notifications lists the unread chats
  (@mentions first); a click opens the chat's last messages with a reply field that sends in Teams.
  During a meeting a capsule beside the notch shows the mic and the time; its drop-down has mic,
  camera, hand, share and Leave (asks once more). Settings › Chats › Teams: on/off, a global mute
  shortcut, and a warning when you talk while muted (microphone level only). `teams.log`. The Teams
  tab has its first-use tip; What's new lists it.
- Pinch back to the notch's edge (N-27): a panel opened from the closed notch's edge (a drop-down,
  a badge, a badge list row, a notification peek) closes with a two-finger pinch over it.
- Home tiles (HT-42…HT-45): *Calculator* (2×2) counts on the tile with its own keypad; *Days*
  (5×1) shows the Calendar's day strip and the picked day's first events, a swipe over it steps the
  days. Tiles can be dragged to another place in the notch's Home, with a dashed frame where they
  will land.
- Settings › Modules: an eye button beside each switch shows or hides the module among the modules
  without opening the row (M-23).
- Test builds and public releases (U-6…U-10): versions `1.x.y` with y > 0 are test builds,
  published as GitHub prereleases that only apps with *Settings › About › Beta updates* install;
  `1.x.0` goes out to everyone. About shows "test build" next to such a version.
  `scripts/install.sh` turns beta updates on when it installs a test build. Onboarding unchanged
  (no tour step or tip covers updates).

### Changed
- Device notices (Apple Watch, monitor, AirPods…) under the notch are one row, the size of
  "Claude finished"; only wider when batteries or quick buttons need the room (DV-15).
- Spencer menu starts with Active workspace like Spencer's own menu, with its icons: Restore
  Workspace and Update Workspace › All Spaces / Current Space Only. "Update current layout" moved there;
  "Forget this display setup" is gone (SL-11).
- What's new of a public release goes module by module: one page each with Back, Next, Got it
  on the last page and Skip to leave the rest; it sums up the test builds before it, so 1.8.0
  shows everything since 1.7.2 once (WN-9, WN-10).
- Tour brought up to date: Spread and pinch on the Move between modules step, devices and system
  warnings among the indicators, Teams meeting controls, black notifications under Appearance,
  Teams among the notification sources, Spencer's workspace actions on the last step.
- Spencer button: Spencer's own menu bar bell, grey like the other buttons; layouts whose displays
  are not all connected are greyed out (read-only from Spencer's database); no "Pick a layout"
  line; Update current layout comes before Switch automatically (SL-7, SL-8). The tour's text
  still fits.
- Month and Notepad tiles are 1×2 (one row, two columns) (HT-52, HT-53).
- The day strip's today is large and bright only while picked; otherwise blue but dim (K-21).
- Buttons beside the notch are 24 pt wide so seven fit (SL-1).
- Days tile: five days (today ±2) and the day's first three events with the calendar colour (HT-46).
- Month tile is 2×2 (HT-49).
- Tiles take their module's colours: AI usage blue/orange/red, memory pressure, network ↓ blue ↑
  green, disk, battery green/red, pomodoro, music progress, reminder list colours (HT-50).
- Black over glass: the black is exactly the menu bar's height, the line right under it (D-26).
- The line between two notifications under the notch runs full width like the glass rim, brightest
  at its ends, so it melts into the panel's edge (E-29).
- Notifications and device notices hanging under the notch take the chosen design, their top
  black like the notch (D-25).
- Settings search fields start at the left and fill the row; the hint goes once you click in (SD-20).
- Tasks in the notch: no quick add field; both columns line up side by side, New task adds, the
  options moved to a ••• menu in the bottom bar (R-22). Every due date is white text in a filled
  bubble, Today / Tomorrow / overdue keep their colour in the fill (R-21).
- Onboarding: the Home and Tasks tips and module texts mention dragging tiles and New task.

### Fixed
- The Phone app no longer gets stuck "not responding" after calls: Wingmate hides it at most
  twice a call instead of every second, and no longer walks its windows every second (P-6).
- Switch automatically works without a remembered layout: when the displays change, the layout
  made for exactly these displays is offered with the countdown (e.g. Mac+iPad on connecting the
  iPad, MacBook on disconnecting). No second offer for a layout restored in the last minute
  (SL-9, SL-10).
- The Calendar tile stays inside its tile, with the same gap as the others; a compact month when
  the full one does not fit (HT-54).
- Calendar and Agenda tiles list all of today's remaining events and scroll inside the tile; at
  the end the Home scrolls on (HT-55).
- Two sticky notices (e.g. What's new and Claude finished) stand one under the other; the new
  one no longer covers the earlier one (E-30).
- A pinch out that opens the notch gives one haptic tap, not two (N-30).
- Focus follows the mouse no longer switches to the window behind the notch while the pointer is
  on it (F-19).
- The day strip centres the picked day on the first opening too (K-20).
- Black over glass: module tab pickers no longer touch the line (D-27).
- The Notepad's hint disappears completely with the first keystroke (HT-53).
- Swiping over the calendar's day strip steps the days again (in the merged Calendar | Weather
  module the strip sat below its fixed zone) (K-18).
- The shown day is always in the middle of the day strip, also right after opening the notch (K-19).
- The Weekly and Limits tiles show the weekly usage again (HT-48).
- The Custom… colour panel of the menu bar colour opened behind the notch and the tint; it is now
  in front (MB-16).
- Teams in a background tab showed "No browser window shows Teams" (MT-13): now "Teams is in a
  background tab", with a Move Teams to its own window button; the Teams tab's tip says so.
- Beeper: an answered unread card stays open, with my replies, until another card opens or the
  notch closes (BP-21).
- Google Chat: messages in a group conversation show their sender before the line (GW-32).

## [1.7.2] - 2026-11-26

### Changed

- Settings › Modules › Home: the small Home is centred and five columns wide like the normal panel; a tile lands on the place it is dropped (any of the five in a row), tiles it covers move on, and an empty row below always takes one more. While a tile is over it a faint grid shows the cells and where the tile would go. The Home in the notch is as wide as its widest row, at least three tiles (HT-38, HT-39).
- Dragging a tile out of the small Home no longer turns it or the catalog red: a small red minus follows the pointer, like the green plus when adding (HT-37).
- The Back to Home choice is back (Pinch or Swipe down); every way back shrinks the module into its tile like the ‹ Home button, and the rest of a swipe no longer scrolls the Home (HT-40, HT-41).
- Settings › Menu bar › Color: the Middle color switch is gone; the gradient runs Left to right, Right to left, Top to bottom, Bottom to top or Center, which shows the middle color (MB-15).
- Onboarding: the Home tip names the Back to Home choice and dropping tiles in place.

### Fixed

- The pinch back to the Home works: it is read from the system's gesture events, whichever app is active (HT-40).
- Pill on external displays: badge lists, and everything else dropping down, open like with the Notch style instead of as a capsule cutting their edges; the top corners are as round as the bottom ones (D-23).
- A badge's list takes the Liquid glass and Black to glass design, like the tasks counter's (B-14).

## [1.7.1] - 2026-11-26

### Fixed

- Going back from a module opened from a Home tile: pinch and swipe down over the top row both work now, the pinch also while another app is active; the Back to Home choice is gone. `home.log` notes the opened tile and the way back (HT-12, HT-35, HT-36).

### Changed

- Settings › Modules › Home: the tile editor spans the full settings width; a tile dragged out of the Home shows a red minus and comes off wherever it is dropped; each catalog tile has a grey + (green on hover) that adds it; the module groups fold and stay folded. Scrolling stops when the Home preview reaches the top and scrolls the catalog to its end first, then the settings go on (HT-30…HT-34).
- Settings › Modules remembers which rows are open; Collapse all in the Modules header closes them (SD-19). Onboarding: the Home tip names both back gestures and the + button.

## [1.7.0] - 2026-11-25

### Added

- Home tiles (HT-1…HT-29): the Home shows a grid of tiles from your modules that grows with the panel and scrolls, in six sizes (1×1, 1×2, 2×1, 2×2, 2×3, 3×2). Click a tile and its module grows out of it; pinch with two fingers, or swipe down over the top row (Settings › Modules › Home › Back to Home), or click ‹ Home to shrink it back. 57 tiles across every module: clock and world clock, Today (next event, weather, reminders, each opening its module), a month that pages with a swipe, week, agenda and a large calendar, weather now, hourly, 5 days and rain, unread badges, latest notifications, Mail, reminders with ticks, latest note, to-dos, a quick note field, the calculator's result, AI usage rings and bars, the last chat and an Ask field, Mac and device batteries, clipboard items to copy again, the tray's files, Spotify with play and next, each System reading on its own plus top processes, the Terminal and a Run button for a set command, timer, stopwatch, pomodoro, quick toggles, Keep Awake and the version. Arrange them in Settings › Modules › Home: a small Home to drag tiles in, reorder or remove (×), the tiles by module (drag or double-click to add), the World clock's zone and the Run tile's command, and Reset to default. Files cannot be dropped on tiles (the notch's own drop zone takes them), so there is no AirDrop tile. Onboarding: the Home's description and first-use tip now explain the tiles and the way back.

## [1.6.1] - 2026-11-25

### Fixed

- Swiping over a tab picker steps from the tab now shown, so Tools goes through all its tabs instead of flipping between two; over the Calendar | Weather picker a swipe switches the tabs instead of the days (S-7).
- Quick toggle tiles keep a fixed line for their note, so "Click again to empty", "No disks" or a Keep Awake end no longer push the row down; the Empty Trash confirmation is red (QT-11). Onboarding: tour and tips unchanged (no gesture or setting moved).

## [1.6.0] - 2026-11-25

### Added

- AI usage with several Claude accounts: Settings › General › AI usage accounts › Add account signs in another account (for example the Claude desktop app's) in the browser; Wingmate keeps and renews that sign-in in its own keychain item. The AI Usage view shows the account whose session is growing (Auto) or the one picked by hand, with its name and a green dot while in use. The notch ring follows the account nearest its limit, and its hover lists every account's session by name; alerts carry the account's name. With one account nothing changes (CL-8…CL-15). Onboarding: the AI Usage module text and tip mention the second account.

## [1.5.0] - 2026-11-25

### Changed

- Quick toggles moved out of the Tools module into the top row: the switch button beside Settings shows only the toggle tiles, and a click, a module icon, a swipe or Settings closes them. Switch the button off or move it in Settings › Appearance › Buttons beside the notch; off also stops the toggles' shortcuts and indicators. The muted microphone and Keep Awake indicators open the toggles (QT-6, QT-9, QT-10).
- Toggle tiles: Hide Desktop Icons and Show Hidden Files are gone; new are Hide Dock, Display Sleep, Empty Trash (a second click within 3 seconds empties it) and Eject Disks (QT-7). Drag a tile in the notch to reorder; the order is the same as in Settings › Tools (QT-8). Onboarding: the Tools module text, the last tour step and the removed Toggles tab tip follow this.

- Every module's tab picker can be swiped: with the pointer over the tabs (Tools, Clipboard, merged modules such as System, the AI header…), a two-finger swipe steps the tabs; at either end, or elsewhere in the module, it switches modules. New modules get this without extra code (S-6). Onboarding: the tour's Swipe sideways step mentions the tab rows.

### Fixed

- Finder, Spotlight and Launchpad show the app as Wingmate instead of Wingmate: the plain Info.plist name now matches the file name Wingmate.app, so macOS uses the localized name (WM-3). Onboarding: no tour step or tip names the app file, so none changed.

## [1.4.0] - 2026-11-25

### Changed

- New app icon: an open notch hanging from the top edge with music and a waveform, two wing buttons under it, on frosted glass. It has a light and a dark version and follows the system appearance on macOS 26 and later (G-10). Onboarding: no tour step or tip shows the icon, so none changed.

## [1.3.1] - 2026-11-25

### Fixed

- Gmail via Apple Mail with the Primary label: Inbox mail whose copy sits in Mail's Primary mailbox counts again, so the badge and the mail notifications no longer stay at 0. When no Inbox mail carries the Primary label (its Gmail filter does not run), the whole Inbox counts instead of 0; `mail.log` notes per Gmail account whether the label mailbox exists and how much Inbox mail has it, counts only (GM-17).

### Changed

- Settings › Modules: the Swipe up sections come before the Module strip (SD-18).

## [1.3.0] - 2026-11-25

### Changed

- The tour opens from the notch instead of a separate card and keeps it open until it ends; ← → page, Esc skips. Open and close and Move between modules explain the gestures instead of waiting for them (OB-36). Onboarding: the tour steps describe this.
- First-use tips: every module and every tab of Notifications, Tools, Clipboard and Tray has its own two or three sentences covering all its functions; the rewritten tips show once after the update (OB-37).
- Settings: the long app lists (App badges › Add an app, Notifications › Apps and Websites) open right away; app icons are read once (SD-17).
- Settings: every search field looks and works the same, the Weather place search included (SD-16).

### Removed

- Settings › About › Go back to X; going back is `./scripts/install.sh vX.Y.Z` (RF-21).

## [1.2.0] - 2026-11-25

### Added

- Wings on a large display (1800 pt wide or more): two more upcoming events, up to 9 apps, 5 clipboard items a side, 8 tray files, 8 devices, and the next six hours' weather with today's high and low (PV-75).

### Changed

- What's new opens from the notch instead of a separate window: after an update the "Wingmate updated" notice stands under the notch without an X and cannot be swiped away; the first hover opens What's new in the notch, and Got it removes it. A notice that takes its place gives it back; an update without an entry shows "Fixes and small improvements" (WN-6…WN-8).
- The tour card always hangs right under the notch and can no longer be dragged; while practising it slides down under the opened notch and back (OB-34, OB-35). Onboarding: the What's new entry for this version describes it.
- The Tools module is as tall as the Pomodoro needs, without the empty band at the bottom (TM-22).

## [1.1.0] - 2026-11-25

### Added

- What's new: after an update, a card shows once what arrived since the version you had; not on a first install, where the tour runs (WN-1…WN-5).
- Settings › General › End tour, beside Replay tour: stops a running tour and turns the modules' first-use tips off; Replay turns them back on (OB-32).

### Changed

- The tour is a card under the menu bar that is exactly as big as its content; a long step scrolls while its title and buttons stay on screen. Drag it by its background or the handle at the top (OB-30, OB-31).
- Choose your modules: one row per module with two or three sentences about what it does (OB-33).

## [1.0.0] - 2026-11-25

### Added

- First-launch tour in the notch: nine short steps that practise opening, closing and switching on the real notch, pick the modules, show what appears beside the closed notch, the power moves, the look and the permissions the chosen modules need. Skip it any time; a tour left half way continues at the next launch (OB-1…OB-25).
- Settings › General › Replay tour starts the tour again at once (OB-5).
- First-use tips: one line at the bottom of a module the first time it opens after the tour, and once a tip about resizing (OB-26…OB-29).

### Changed

- The app is now called Wingmate in Finder, Spotlight, System Settings, the permission prompts and everywhere in its interface. Its bundle id, folders, logs and repository keep the Wingmate name, so permissions and settings stay (WM-1, WM-2).

## [0.113.0] - 2026-11-24

### Added

- Weather: Current location or a saved place; save up to 5 places and tick the one to show, which also stands in when the current location is not known (WX-9).
- Hovering the Tools beside the closed notch shows the tool's controls instead of opening the module: timer Pause/Resume, +1 min, X; stopwatch Start/Pause, Lap, Reset; pomodoro Start/Pause, Next, Reset; Unmute and Keep Awake off; an arrow opens the module. They drop down under the notch, or widen sideways in Wings and with small notices beside the notch (TM-19, TM-20).

### Changed

- A module with tabs keeps one size on every tab: the size of the tab that needs the most room (System | Batteries, Chat | Usage, Calendar | Weather, Notifications with its wide Beeper tab, Tools). A resized size is kept for the whole module, not per tab (RS-7, MG-8).
- The Tools module opens taller, and the pomodoro ring fits the height it gets, so the tab picker no longer slides up (TM-18).
- The stopwatch shows beside the notch by default, also stopped until it is reset (TM-21).

### Fixed

- The weather never loaded: Location Services need their entitlement under the hardened runtime; without a place the tab no longer keeps spinning (WX-10).

## [0.112.0] - 2026-11-24

### Added

- Tools module with Timer | Stopwatch | Pomodoro | Toggles tabs, each switchable in the new Settings › Tools (TM-1, TM-2).
- Timer: preset times, typed times (`12`, `1:30`, `90s`, `1h 15m`), names, up to 5 at once, pause, +1 min; recent custom times (TM-7…TM-9).
- Stopwatch with laps (fastest green, slowest red) and Copy; optional time beside the notch (TM-10…TM-13).
- Pomodoro: Focus, short and long breaks, auto-start options, Shortcuts at focus start and end, today's count and a 7-day chart (TM-14…TM-17).
- The running timer or pomodoro beside the closed notch; one ending within a minute comes right after the meetings; hover opens its tab. End notice with sound; times survive a restart and sleep (TM-3…TM-6).
- Quick toggles: Keep Awake (with lengths), Do Not Disturb (via two Shortcuts), Dark Mode, Mute Microphone, Night Shift, Hide Desktop Icons, Show Hidden Files, Lock Screen; reorderable, each with a global shortcut; muted mic and Keep Awake beside the notch (QT-1…QT-5).
- HUD announcements: charger, Focus, Caps Lock (off by default), Low Power Mode, toggle shortcuts, in the volume HUD's style (HA-1…HA-4).
- Weather tab in the Calendar (Calendar | Weather): now, 24 hours, 7 days, from Open-Meteo with only the rounded place sent; automatic location or a city (WX-1…WX-6).
- Morning forecast at the day's first unlock after a set time, with a rain line (WX-7, WX-8).

## [0.111.0] - 2026-11-24

### Added

- Settings › About: after an update, "Go back to X" installs the version it came from (with the same checks as an update) and turns off automatic updates so it stays; `./scripts/install.sh vX.Y.Z` with an older version also turns them off (RF-21).
- The keyboard lock ends by itself after 3 minutes, or when Esc is held for 3 seconds (RF-4).
- Open, close and module switches show as signposts (category "notch") in Instruments (RF-16).

### Changed

- Haptics play on the trackpad's own motor, so they are felt although Wingmate is never the active app: the three-finger swipe up, every sideways swipe (modules, the module strip, Notifications and Tray tabs, wings), flicking a notice or meeting away, swiping back to the wings and swiping down to open fully. Where the motor is missing the system haptics play as before (H-8).
- Views redraw only when what they show changes: the notch no longer redraws as a whole for every Stats, badge or music update (RF-13); chained animations wait for the previous one to end instead of a fixed time (RF-14).
- Background checks run only while their feature is on, pause while the displays sleep or the Mac is locked, and look three times less often on battery or in Low Power Mode (RF-8…RF-10). The Mission Control watch reads the window list about once a second instead of 3 times a second (RF-7); notifications come from the database's file watch, with a 30 s fallback (RF-12); the menu bar is measured when the app, the display or the badges change (RF-12); clocks that show hours and minutes redraw once a minute (RF-11).
- Replies typed into Google Chat or a linked conversation, and AI answers pasted into an app, are marked transient: no clipboard history keeps them, and the whole previous clipboard (images and files too) comes back afterwards (RF-5).
- Replying by typing waits for the conversation's field, not a fixed 2.5 s; the Google Chat jump waits for its window and checks the conversation as soon as it shows (RF-15).
- Continuing an AI chat in Terminal quotes every part of the command (RF-6).
- CI actions are pinned to commit hashes, and a release without the signing certificate fails instead of building an unsigned app (RF-2, RF-3).
- Housekeeping: unused code removed, one place each for AppleScript, key presses and the clipboard around them, tests grouped by feature, CHANGELOG entries before 0.90 in `docs/CHANGELOG-archive.md` (RF-17…RF-20).

## [0.110.0] - 2026-11-24

### Changed

- Settings › Modules › Swipe-up modules looks like Modules in the strip: one drop-down list with a handle and a switch per module, dragged to reorder; the separate "Add a module" list is gone (QS-18).
- The swipe up itself gives a haptic tick when the row drops down or a quick swipe opens a module (QS-18).
- No name tooltip on the module icons of the top row and the module strip (M-22).
- System: no "System" title; the Options sit beside the System | Batteries tabs, and a sixth Speed tile shows the download and upload speed; the Network tile shows the local IP and the traffic graph (SY-13).

## [0.109.0] - 2026-11-24

### Changed

- Swiping over the module icons no longer builds every module it passes: their last look slides past, and only the module the swipe stops on is built (M-20).
- Swiping over the module icons: with the fingers on the trackpad it steps by the distance moved, the run-out after letting go no longer steps; letting go with a fast flick jumps to the first or last module (M-21).
- Settings › Modules: a hidden module's eye sits left of its switch, so the switches line up; the opened options have a little more room between rows (M-19).

### Fixed

- The Tray no longer stutters: its file list is read in the background and only when something changed, file places and icons are kept instead of being looked up on every redraw (FT-16).
- The notch's top row can no longer slide out of view in any module: a module taller than its room is cut instead of pushing the row up, and no "scroll into view" can move the notch content; a shift that still happens is undone and logged in notch-layout.log (N-26).

## [0.108.0] - 2026-11-24

### Added

- Any module can be hidden from the modules (Settings › Modules › › › "Among the modules"): it keeps running, its notices and menu bar icon still work, and it opens with its shortcut or from the swipe-up row. When the module opened last is hidden, the notch opens on the first listed one (M-18).

## [0.107.0] - 2026-11-24

### Changed

- Google Chat replies are faster: "Sent" shows as soon as the message goes out, arrival is checked in the background (a notice comes if it never shows up), and the web app goes back to Home afterwards (GW-30, GW-31).
- Swiping over the module icons or the calendar's day strip steps one at a time, faster for a stronger flick, instead of jumping to the end (M-17, K-17).
- The swipe-up module switcher always starts on the module opened last, also while it is open, and ticks with haptics as the choice moves (QS-16, QS-17).

### Fixed

- The Calculator no longer slides the notch content up and hides the top row (SZ-18).
- Switching off the AI module is smooth: answers are formatted once and only the visible ones are built, and the keyboard is handed back after the slide (AI-18, N-25).

## [0.106.0] - 2026-11-24

### Changed

- The Join button of a meeting beside the notch (announced, unfolded on hover, Calendar Wings) sits nearest the notch, the first thing the pointer reaches (PV-74).

## [0.105.0] - 2026-11-24

### Changed

- Clicking a chat in an app badge's drop-down opens the notch with that chat's card already open and its reply field ready for typing (B-10f).

## [0.104.0] - 2026-11-24

### Added

- Finished downloads go on top of the tray by themselves and leave it after 3 days; Settings › Tray: "Keep downloads in the tray" and "Downloads leave the tray" (FT-15).
- Clicking a notification card opens its reply field ready for typing, no click into the field needed; a click on a message of the card under the notch does the same (E-27).

### Changed

- Settings › Appearance, under Wingmate Wings: "Small notices beside the notch" switch, in place of the Small notices picker in Notifications; the pop-ups stand beside the notch without the rest of Wings (PV-73).

## [0.103.0] - 2026-11-24

### Added

- Tasks counter drop-down: one small open button (square with an arrow) beside the ×, opening the Tasks module (R-20).

### Changed

- The screenshot mode chooser and the shot pop-up under the notch take the Liquid glass / Black to glass design (SH-16).
- Google Chat replies always go out in the background through the web app; Google Chat no longer comes to the front. If it can't be done, the text is copied (GW-29).

### Fixed

- Calculator: the panel's top row no longer slides out of view when it opens or while typing (SZ-17).

## [0.102.0] - 2026-11-24

### Added

- The swipe-up row takes modules that are off too: picked, the module opens and runs while the notch is open (QS-15).

### Changed

- System opens on its System tab, AI on Chat; a tab picked by hand stays until the next pick, across restarts, as do the Clipboard and Tray tabs (MG-10).
- Animations are faster again: 0.23 s and 0.13 s (D-22).

### Fixed

- No scroll arrow in the iPad menu, which slid it down on hover (TB-11).
- Focus follows the mouse off the open notch in modules that do not type (e.g. System) too (F-18).
- The Calendar opens without a jerk: the day strip and the events are in place from the first frame (K-16).

## [0.101.0] - 2026-11-24

### Added

- Google Chat: *Mark as read* (check button) on the Google Chat cards, read in the web app in the background (GW-28).
- Notifications: during a macOS Focus the notch shows no new notifications again; *Allow during Focus* per source lets an app through (E-20d).

### Changed

- The iPad menu opens right below its button, centred (TB-9).
- No notch on an iPad used as a display (TB-10).
- Every module's empty state uses the same 13 pt text as the AI's *Ask … anything* (D-20).
- The base animation tempo is faster again: 0.27 s and 0.15 s (D-21).

### Fixed

- Pinned Google Chat conversations show the sender, not "Pinned conversation" (GW-27).
- No green "+" beside the pointer while dragging rows in the settings (M-16).
- With the notch open, focus follows the mouse to another app without a click (F-17).

## [0.100.0] - 2026-11-24

### Added

- Menu bar spaces: *Dot*, *Dots* and *Double line* styles, and *Hide when alone*: the space shows only while a menu bar icon stands left of it (MB-13, MB-14).
- Beeper: *Mark as read* on the unread chat cards, in the chat header and by right-clicking a chat in the list (BP-20).
- Settings open on the page you opened last (SD-15).

### Changed

- *Liquid glass* looks like the glass part of *Black to glass* again; three designs: Black, Liquid glass, Black to glass (D-14f).
- The module switcher (now *Swipe-up modules*) and the *Module strip* settings moved to *Settings › Modules* (QS-13, QS-14).
- One tempo for every animation: the notch opens ~15% faster and everything else follows it; the Calendar's large view opens smoothly (D-19).

### Removed

- Focus-based silencing of notifications and badges, with its settings (E-20c).

### Fixed

- *Clipboard › Saved*: reordering no longer stutters or gets stuck (CB-9).
- *Settings › Modules*: rows can be dragged to reorder again (M-15).

## [0.99.0] - 2026-11-24

### Added

- *Settings › Appearance › Accent strength*: how strong the accent colour in the glass is (D-17f).
- *Clipboard › Saved*: drag the rows to reorder them; ⌥⇧V shows them in the same order (CB-8).

### Changed

- The *Original* look is gone; the refined look is the only one (D-14e).
- The iPad button looks and hovers like the buttons beside it; its menu keeps *Mirror or extend to*, *Link keyboard and mouse to* and *Display Settings…* (TB-8).
- Hover highlights are rounder: a capsule on icon buttons, a softer curve on rows (D-15j).
- Module swipe is less sensitive and smoother on long swipes (M-14).

### Fixed

- *Black to glass*: the accent colour now really shows in the glass (D-17e).
- Settings lists: a dragged row no longer stays grey or flies back after it is let go (SD-14).

## [0.98.0] - 2026-11-24

### Fixed

- *Black to glass*: the accent colour now shows in the glass (D-17d).

## [0.97.0] - 2026-11-24

### Added

- *App badges › Add an app*: each app has an icon picker; *Add* adds it with the chosen icon, *Choose image…* adds it with your image (B-13).

### Changed

- *App badges*: the icon picker is a framed button with a small arrow; it opens a panel with the app icon, the preset icons as a grid (the brand marks too) and *Choose image…* (SD-11).
- *Notifications* and *Chats* sources: the switch stands at the row's edge, the "own rules" mark and the rules arrow before it (SD-12).
- Batteries is always a tab of System and AI Usage always a tab of AI; they no longer appear in *Settings › Modules* (MG-9).
- *Screenshots* modes: no order number; the switch stands at the row's edge (SD-13).

### Fixed

- *Accent colour in the glass* uses the accent colour set in macOS (*System Settings › Appearance*), not always blue, and follows a change at once (D-17b). With the Black design its switch is inactive and shown off (D-17c).
- Black to glass: with *Accent colour in the glass* off, the glass no longer turns as black as the top, so the fade from black to glass shows again (D-18b).

## [0.96.0] - 2026-11-23

### Added

- Trial: *Settings › Appearance › Accent colour in the glass* (on by default) mixes a touch of the system accent colour into the glass's dark tint, so Liquid glass and Black to glass look less grey (D-17).
- Trial: *Settings › Appearance › Crisp look* (on by default): the glass is clearer and tinted deeper over a full background blur, grey fills on cards and rows are lighter and the text is brighter, so the notch looks less grey while staying monochrome (D-18).

### Fixed

- Settings: the switches of *App badges*, *Notifications* sources and *Screenshots* modes stand in one column again; a badge's own icon, the "own rules" mark or the order number no longer pushes them sideways. A hidden badge shows its time beside the name and comes back with the eye button (SD-10).

## [0.95.0] - 2026-11-23

### Changed

- Module switcher: the swipe-up row shows the modules you choose in *Settings › Switcher › In the swipe row* (drag to reorder, − to remove, add from *Add a module*), no longer the ones with a shortcut; after updating it starts with those. The row keeps your order and starts on the module opened last; it always stays in one row, the drop-down widens for more modules (QS-10…QS-12).
- Settings look the same everywhere: *App badges* is a grouped form like the other pages, its apps look like the apps under *Notifications*. Long lists (*Notifications › Apps* and *Websites*, *App badges › Add an app*, *Switcher › Add a module*) are closed until opened and have their own search inside (SD-1…SD-4).

## [0.94.0] - 2026-11-23

### Added

- Smart opening: for 5 minutes after a notification (1–15, *Settings › Appearance › Smart opening*), every opening by hover shows its module: Notifications on the Beeper, Google Chat or All tab, Batteries for a device, Tray for a download, Calendar for a meeting announcement (not the AI's notices). Only a meeting in progress comes before it; deleting the notification ends it (SO-9, SO-10).
- Module switcher: a three-finger swipe up shows the modules that have a shortcut, the last opened first; swipe sideways to pick, lift to open it like its shortcut, swipe back down to cancel; a quick swipe opens the last module at once. On by default, 3 or 4 fingers in *Settings › Switcher › Modules*. macOS's Mission Control swipe must be set to four fingers or off (QS-1…QS-9).

## [0.93.0] - 2026-11-23

### Fixed

- Google Chat: a Home list row with only "1 notification" (old spaces keep it after reading) no longer counts as unread, so the badge no longer stays at 3 with nothing unread (GW-26).
- Google Chat: an unread conversation gets its card unless a notification belongs to that conversation alone; when one still gets no card, the log says why (GW-25).
- The notification list's header counts the open tab's notifications, not every tab's (UM-11).

## [0.92.0] - 2026-11-23

### Changed
- Google Chat reads the Safari web app's Home list: the badge counts its unread messages, and the badge's hover list and the cards show each unread conversation's last message with its sender (GW-21, GW-22, GW-23).
- Settings › Google Chat says whether message text can be read; it can't while the web app's window is minimized to the Dock (GW-24).
- Gmail via Apple Mail can count only Gmail's Primary tab: with a Gmail filter that labels category:primary mail "Primary", only the Inbox mail with that label counts (GM-16).

## [0.91.0] - 2026-11-23

### Changed
- A highlighted Google Chat network's badge shows the same white Google Chat mark as the Google Chat web app's badge (BP-19).
- A two-finger swipe over the tasks counter's drop-down switches between its lists (R-19).

### Fixed
- A long swipe over the module icons stops at the first or last module instead of bouncing on with the momentum (M-13).
- Google Chat chats in Beeper no longer show the organisation's network bot (e.g. "Example Org") in their name; such chats count as one-to-one (BP-18).

## [0.90.0] - 2026-11-23

### Added
- Terminal module: your login shell in the notch, as in Terminal (xterm-256color, full-screen programs, mouse, ⌘C/⌘V/⌘A/⌘K, ⌘+/⌘−/⌘0 font size). Shells keep running while the notch is closed; tabs (⌘T, ⌘W, ⌘1…⌘9), "Open in Terminal" in the tab's folder, dropped files paste their quoted paths, and typing keeps the notch open for 10 s (TE-1…TE-9).

### Changed
- A two-finger swipe over the module icons in the open panel switches modules, as many as the swipe's length and momentum reach (M-12).
- Coming from a badge or counter beside the notch, the notch opens only after the pointer rests on it for 0.6 s (N-24).
- App icons of badges and notifications are black and white (B-12, E-26).
- Every network connected in Beeper (e.g. Telegram, Google Chat) can be highlighted, even without a recent chat (BP-17).
- Linking the keyboard and mouse to an iPad happens in the background without bringing System Settings forward; a linked iPad is ticked and unlinks the same way (TB-7).

### Fixed
- The switcher's swipe counts only fingers really on the trackpad: lifting fingers no longer cancel the switch, a resting thumb no longer opens it, and sideways drift no longer cancels it (AS-21).
- The tasks counter's list picker shows whenever open tasks are in several lists, not only when today's are (R-18).

Older versions (0.89 and before): [docs/CHANGELOG-archive.md](docs/CHANGELOG-archive.md).
