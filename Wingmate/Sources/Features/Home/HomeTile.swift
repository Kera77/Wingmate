import Foundation

/// A tile's size in rows and columns (spec HT-2): 1×2 is one row tall and two columns wide.
struct TileSize: Hashable, Sendable {
    let rows: Int
    let columns: Int

    static let small = TileSize(rows: 1, columns: 1)
    static let wide = TileSize(rows: 1, columns: 2)
    static let tall = TileSize(rows: 2, columns: 1)
    static let large = TileSize(rows: 2, columns: 2)
    static let wideLarge = TileSize(rows: 2, columns: 3)
    static let tallLarge = TileSize(rows: 3, columns: 2)
    /// One row across the five columns (spec HT-43).
    static let strip = TileSize(rows: 1, columns: 5)
    /// The Days tile two rows tall (spec HT-93).
    static let stripTall = TileSize(rows: 2, columns: 5)
    /// The Planner, like the Calendar module (spec HT-73).
    static let planner = TileSize(rows: 2, columns: 4)
    static let full = TileSize(rows: 3, columns: 5)

    /// Saved after a tile's place: `2x3` (spec HT-59).
    var saved: String { "\(rows)x\(columns)" }

    init(rows: Int, columns: Int) {
        self.rows = rows
        self.columns = columns
    }

    init?(saved: String) {
        let parts = saved.split(separator: "x").compactMap { Int($0) }
        guard parts.count == 2, parts[0] > 0, parts[1] > 0 else { return nil }
        self.init(rows: parts[0], columns: parts[1])
    }

    var label: String { "\(rows)×\(columns)" }
}

/// A tile the Home can show (spec HT-14). The raw value is the saved id, `module.tile` (spec HT-15).
enum HomeTile: String, CaseIterable, Identifiable, Sendable {
    case clock = "home.clock"
    case worldClock = "home.worldClock"
    case today = "myDay.today"
    case month = "calendar.month"
    case nextEvent = "calendar.nextEvent"
    case week = "calendar.week"
    case agenda = "calendar.agenda"
    case calendarView = "calendar.calendarWide"
    case planner = "calendar.planner"
    case days = "calendar.days"
    case day = "calendar.day"
    case weatherNow = "weather.now"
    case hourly = "weather.hourly"
    case fiveDays = "weather.fiveDays"
    case rain = "weather.rain"
    case unread = "notifications.unread"
    case latest = "notifications.latest"
    case mail = "notifications.mail"
    case remindersOpen = "reminders.open"
    case upcoming = "reminders.upcoming"
    case remindersToday = "reminders.today"
    case latestNote = "notes.latest"
    case favoriteNotes = "notes.favorites"
    case todos = "notes.todos"
    case quickNote = "notes.quickNote"
    case lastResult = "calculator.lastResult"
    case keypad = "calculator.keypad"
    case notepad = "calculator.notepad"
    case fiveHour = "claudeUsage.fiveHour"
    case weekly = "claudeUsage.weekly"
    case limits = "claudeUsage.limits"
    case aiApps = "claudeUsage.apps"
    case chat = "claudeChat.chat"
    case ask = "claudeChat.ask"
    case claudeSessions = "claudeSessions.list"
    case cleaner = "stats.cleaner"
    case batteryMac = "battery.mac"
    case devices = "battery.devices"
    case lastCopied = "clipboard.last"
    case recentClips = "clipboard.recent"
    case cleanLink = "clipboard.cleanLink"
    case trayFiles = "tray.files"
    case nowPlaying = "music.nowPlaying"
    case cpu = "stats.cpu"
    case memory = "stats.memory"
    case swap = "stats.swap"
    case network = "stats.network"
    case disk = "stats.disk"
    case macBattery = "stats.battery"
    case topProcesses = "stats.processes"
    case terminal = "terminal.terminal"
    case run = "terminal.run"
    case timer = "tools.timer"
    case stopwatch = "tools.stopwatch"
    case pomodoro = "tools.pomodoro"
    case shortcuts = "appleShortcuts.shortcuts"
    case quickToggles = "tools.quickToggles"
    case keepAwake = "tools.keepAwake"
    case screenTime = "screenTime.today"
    case search = "search.search"
    case version = "home.version"

    var id: String { rawValue }

    private struct Info: Sendable {
        let feature: FeatureID
        let title: String
        /// The sizes it can take, its default first (spec HT-58).
        let sizes: [TileSize]
        /// Words the notch's tile drawer finds it by, besides its and its module's names (spec HT-63).
        var keywords = ""
    }

    private static let info: [HomeTile: Info] = [
        .clock: Info(feature: .home, title: "Clock", sizes: [.small, .wide, .large], keywords: "time date óra"),
        .worldClock: Info(feature: .home, title: "World clock", sizes: [.small, .wide], keywords: "time zone city"),
        .today: Info(feature: .myDay, title: "Today", sizes: [.large, .wideLarge], keywords: "summary overview ma"),
        .month: Info(feature: .calendar, title: "Month", sizes: [.wide, .large], keywords: "naptár hónap"),
        .nextEvent: Info(feature: .calendar, title: "Next event", sizes: [.small, .wide, .large], keywords: "meeting join"),
        .week: Info(feature: .calendar, title: "Week", sizes: [.wide, .wideLarge], keywords: "hét"),
        .agenda: Info(feature: .calendar, title: "Agenda", sizes: [.large, .tall, .tallLarge], keywords: "events today meetings"),
        .calendarView: Info(feature: .calendar, title: "Calendar", sizes: [.wideLarge, .tallLarge], keywords: "month events"),
        .planner: Info(feature: .calendar, title: "Planner", sizes: [.planner, .full], keywords: "calendar module meetings day picker"),
        .days: Info(feature: .calendar, title: "Days", sizes: [.strip, .stripTall, .full], keywords: "day strip meetings"),
        .day: Info(feature: .calendar, title: "Day", sizes: [.wideLarge, .large, .tallLarge], keywords: "module strip meetings"),
        .weatherNow: Info(feature: .weather, title: "Now", sizes: [.small, .wide, .large], keywords: "temperature időjárás"),
        .hourly: Info(feature: .weather, title: "Hourly", sizes: [.wide, .wideLarge], keywords: "hours forecast"),
        .fiveDays: Info(feature: .weather, title: "5 days", sizes: [.large, .tall], keywords: "forecast week"),
        .rain: Info(feature: .weather, title: "Rain", sizes: [.small, .wide], keywords: "eső umbrella"),
        .unread: Info(feature: .notifications, title: "Unread", sizes: [.small, .wide], keywords: "badges apps"),
        .latest: Info(feature: .notifications, title: "Latest", sizes: [.wide, .large, .tallLarge], keywords: "messages chats"),
        .mail: Info(feature: .notifications, title: "Mail", sizes: [.small, .wide], keywords: "gmail email levél"),
        .remindersOpen: Info(feature: .reminders, title: "Open", sizes: [.small, .wide], keywords: "tasks to-do feladat"),
        .upcoming: Info(feature: .reminders, title: "Upcoming", sizes: [.wide, .large], keywords: "tasks due feladat"),
        .remindersToday: Info(feature: .reminders, title: "Today", sizes: [.large, .tall], keywords: "tasks due feladat"),
        .latestNote: Info(feature: .notes, title: "Latest note", sizes: [.wide, .large], keywords: "jegyzet"),
        .favoriteNotes: Info(feature: .notes, title: "Favorite notes", sizes: [.wide, .tall, .large], keywords: "star kedvenc jegyzet"),
        .todos: Info(feature: .notes, title: "To-dos", sizes: [.tall, .large], keywords: "checklist"),
        .quickNote: Info(feature: .notes, title: "Quick note", sizes: [.wide, .large], keywords: "scratchpad write"),
        .lastResult: Info(feature: .calculator, title: "Last result", sizes: [.small, .wide], keywords: "számológép"),
        .keypad: Info(feature: .calculator, title: "Calculator", sizes: [.large, .tallLarge], keywords: "keypad számológép"),
        .notepad: Info(feature: .calculator, title: "Notepad", sizes: [.wide, .large, .wideLarge], keywords: "currency számológép"),
        .fiveHour: Info(feature: .claudeUsage, title: "5-hour", sizes: [.small, .wide], keywords: "session limit claude"),
        .weekly: Info(feature: .claudeUsage, title: "Weekly", sizes: [.small, .wide], keywords: "limit claude"),
        .limits: Info(feature: .claudeUsage, title: "Limits", sizes: [.wide, .large], keywords: "session weekly claude"),
        .aiApps: Info(feature: .claudeUsage, title: "AI apps", sizes: [.wide, .large], keywords: "claude chatgpt session weekly limit"),
        .chat: Info(feature: .claudeChat, title: "Chat", sizes: [.wide, .large], keywords: "claude chatgpt"),
        .ask: Info(feature: .claudeChat, title: "Ask", sizes: [.wide, .large], keywords: "claude chatgpt question"),
        .claudeSessions: Info(feature: .claudeSessions, title: "Sessions", sizes: [.wide, .tall, .large], keywords: "claude code"),
        .cleaner: Info(feature: .stats, title: "Cleaner", sizes: [.small, .wide], keywords: "disk space"),
        .batteryMac: Info(feature: .battery, title: "Mac", sizes: [.small, .wide], keywords: "battery akkumulátor"),
        .devices: Info(feature: .battery, title: "Devices", sizes: [.wide, .large], keywords: "battery airpods mouse"),
        .lastCopied: Info(feature: .clipboard, title: "Last copied", sizes: [.small, .wide], keywords: "vágólap"),
        .recentClips: Info(feature: .clipboard, title: "Recent", sizes: [.wide, .tall, .large], keywords: "vágólap history"),
        .cleanLink: Info(feature: .clipboard, title: "Clean Link", sizes: [.small, .wide], keywords: "url tracking utm link"),
        .trayFiles: Info(feature: .tray, title: "Files", sizes: [.small, .wide, .large], keywords: "downloads screenshots folder"),
        .nowPlaying: Info(feature: .music, title: "Now playing", sizes: [.small, .wide, .large], keywords: "spotify song zene"),
        .cpu: Info(feature: .stats, title: "CPU", sizes: [.small, .wide], keywords: "processor"),
        .memory: Info(feature: .stats, title: "Memory", sizes: [.small, .wide], keywords: "ram"),
        .swap: Info(feature: .stats, title: "Swap", sizes: [.small, .wide], keywords: "memory"),
        .network: Info(feature: .stats, title: "Network", sizes: [.small, .wide], keywords: "download upload speed"),
        .disk: Info(feature: .stats, title: "Disk", sizes: [.small, .wide], keywords: "storage space"),
        .macBattery: Info(feature: .stats, title: "Battery", sizes: [.small, .wide], keywords: "charge"),
        .topProcesses: Info(feature: .stats, title: "Top processes", sizes: [.tall, .large], keywords: "apps cpu memory"),
        .terminal: Info(feature: .terminal, title: "Terminal", sizes: [.wide, .large], keywords: "shell"),
        .run: Info(feature: .terminal, title: "Run", sizes: [.small, .wide], keywords: "command"),
        .timer: Info(feature: .tools, title: "Timer", sizes: [.small, .wide], keywords: "időzítő"),
        .stopwatch: Info(feature: .tools, title: "Stopwatch", sizes: [.small, .wide], keywords: "stopper"),
        .pomodoro: Info(feature: .tools, title: "Pomodoro", sizes: [.small, .wide], keywords: "focus"),
        .shortcuts: Info(feature: .appleShortcuts, title: "Shortcuts", sizes: [.wide, .large, .small], keywords: "run"),
        .quickToggles: Info(feature: .tools, title: "Quick toggles", sizes: [.wide, .large, .tallLarge], keywords: "switches"),
        .keepAwake: Info(feature: .tools, title: "Keep Awake", sizes: [.small, .wide], keywords: "caffeine sleep"),
        .screenTime: Info(feature: .screenTime, title: "Screen Time", sizes: [.small, .wide, .large], keywords: "képernyőidő usage"),
        .search: Info(feature: .search, title: "Search", sizes: [.small, .wide], keywords: "find keresés files apps"),
        .version: Info(feature: .home, title: "Version", sizes: [.small], keywords: "wingmate")
    ]

    /// The module the tile opens (spec HT-11); the Home's own tiles open nothing.
    var feature: FeatureID { Self.info[self]?.feature ?? .home }
    var title: String { Self.info[self]?.title ?? rawValue }
    /// The sizes it can take (spec HT-58); the first is its default.
    var sizes: [TileSize] { Self.info[self]?.sizes ?? [.small] }
    /// Its default size (spec HT-58).
    var size: TileSize { sizes[0] }
    var keywords: String { Self.info[self]?.keywords ?? "" }

    /// The allowed size nearest to `rows` × `columns`, for the corner drag (spec HT-65).
    func nearestSize(rows: Double, columns: Double) -> TileSize {
        sizes.min { lhs, rhs in
            let left = pow(Double(lhs.rows) - rows, 2) + pow(Double(lhs.columns) - columns, 2)
            let right = pow(Double(rhs.rows) - rows, 2) + pow(Double(rhs.columns) - columns, 2)
            return left < right
        } ?? size
    }

    /// Finds it by its name, its module's name or its keywords (spec HT-63); an empty search finds all.
    func matches(_ search: String) -> Bool {
        let words = search.lowercased().split(separator: " ").map(String.init)
        guard !words.isEmpty else { return true }
        let haystack = [title, feature.title, keywords].joined(separator: " ").lowercased()
        return words.allSatisfy { haystack.contains($0) }
    }

    /// The first launch's tiles and Reset to default (spec HT-17).
    static let defaults: [HomeTile] = [.clock, .nextEvent, .weatherNow, .remindersOpen, .fiveHour, .nowPlaying]
    /// The defaults' sizes where they are not the first one (spec HT-71).
    static let defaultSizes: [HomeTile: TileSize] = [.clock: .wide, .nowPlaying: .wide]

    /// Tiles with a text field: the Home then takes the keyboard (spec HT-28).
    static let withFields: Set<HomeTile> = [.quickNote, .ask, .notepad]

    /// Tiles with their own settings (spec HT-29).
    static let withOptions: Set<HomeTile> = [.worldClock, .run]

    /// Saved ids back to tiles: unknown ones and repeats are left out (spec HT-15, HT-23).
    /// A saved id, also from before the Info module went (spec M-27) and the Today tile moved to My Day (MD-8).
    init?(saved id: String) {
        if let old = Self.legacy[id] {
            self = old.tile
        } else {
            self.init(rawValue: ["info.version": Self.version.rawValue, "home.today": Self.today.rawValue][id] ?? id)
        }
    }

    /// The size variants saved before v1.20, as a family and a size (spec HT-59).
    static let legacy: [String: (tile: HomeTile, size: TileSize)] = [
        "home.clockWide": (.clock, .wide),
        "calendar.nextEventWide": (.nextEvent, .wide),
        "calendar.agendaTall": (.agenda, .tall),
        "calendar.calendarTall": (.calendarView, .tallLarge),
        "notifications.latestLarge": (.latest, .large),
        "clipboard.recentTall": (.recentClips, .tall),
        "tray.filesWide": (.trayFiles, .wide),
        "music.nowPlayingWide": (.nowPlaying, .wide),
        "music.nowPlayingLarge": (.nowPlaying, .large)
    ]

    static func decode(_ ids: [String]) -> [HomeTile] {
        var tiles: [HomeTile] = []
        for tile in ids.compactMap(HomeTile.init(saved:)) where !tiles.contains(tile) {
            tiles.append(tile)
        }
        return tiles
    }
}

/// One module's tiles in the settings' catalog (spec HT-21).
struct HomeTileGroup: Identifiable, Sendable {
    let feature: FeatureID
    let tiles: [HomeTile]

    var id: FeatureID { feature }

    /// The modules in the given order, each with its tiles; modules without a tile are left out.
    static func catalog(order: [FeatureID]) -> [HomeTileGroup] {
        let features = order + FeatureID.allCases.filter { !order.contains($0) }
        return features.compactMap { feature in
            let tiles = HomeTile.allCases.filter { $0.feature == feature }
            return tiles.isEmpty ? nil : HomeTileGroup(feature: feature, tiles: tiles)
        }
    }
}
