import SwiftUI

/// The Weather tiles (spec HT-14).
struct WeatherTileContent: View {
    let tile: HomeTile
    let size: TileSize
    var weather = WeatherService.shared

    var body: some View {
        if let forecast = weather.forecast {
            switch tile {
            case .hourly: hourly(forecast, count: size.rows > 1 ? 12 : 6)
            case .fiveDays: days(forecast)
            case .rain: rain(forecast)
            default: now(forecast)
            }
        } else {
            TileEmptyView(title: "Weather", text: "No weather loaded")
        }
    }

    /// Wide: now and the next hours; large: now and the next days (spec HT-58).
    @ViewBuilder
    private func now(_ forecast: WeatherForecast) -> some View {
        if size.rows > 1 {
            VStack(alignment: .leading, spacing: 8) {
                nowValue(forecast)
                days(forecast, count: 4)
            }
        } else if size.columns > 1 {
            HStack(alignment: .bottom, spacing: 10) {
                nowValue(forecast)
                hourly(forecast, count: 4)
            }
        } else {
            nowValue(forecast)
        }
    }

    private func nowValue(_ forecast: WeatherForecast) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Image(systemName: WeatherCode.symbol(forecast.now.code, isDay: forecast.now.isDay))
                .symbolRenderingMode(.multicolor)
                .font(.system(size: 18))
            TileValueView(
                title: weather.placeName,
                value: WeatherService.degrees(forecast.now.temperature),
                detail: forecast.today.map { "H \(WeatherService.degrees($0.high))  L \(WeatherService.degrees($0.low))" }
            )
        }
    }

    private func hourly(_ forecast: WeatherForecast, count: Int) -> some View {
        let hours = forecast.hours.filter { $0.time > Date().addingTimeInterval(-3600) }.prefix(count)
        let columns = Array(repeating: GridItem(.flexible(), spacing: 0), count: min(count, 6))
        return LazyVGrid(columns: columns, spacing: 10) {
            ForEach(Array(hours)) { hour in
                VStack(spacing: 3) {
                    Text(hour.time, format: .dateTime.hour())
                        .font(.notch(size: 9))
                        .foregroundStyle(.secondary)
                    Image(systemName: WeatherCode.symbol(hour.code, isDay: hour.isDay))
                        .symbolRenderingMode(.multicolor)
                        .font(.system(size: 13))
                    Text(WeatherService.degrees(hour.temperature))
                        .font(.notch(size: 11, weight: .medium))
                    if count > 6 {
                        Text("\(hour.rainChance)%").font(.notch(size: 8.5)).foregroundStyle(Theme.blue)
                    }
                }
                .frame(maxWidth: .infinity)
            }
        }
    }

    private func days(_ forecast: WeatherForecast, count: Int = 5) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            ForEach(Array(forecast.days.prefix(count))) { day in
                HStack(spacing: 6) {
                    Text(day.date, format: .dateTime.weekday())
                        .font(.notch(size: 11))
                        .frame(width: size.columns == 1 ? 26 : 32, alignment: .leading)
                    Image(systemName: WeatherCode.symbol(day.code))
                        .symbolRenderingMode(.multicolor)
                        .font(.system(size: 12))
                        .frame(width: 18)
                    Spacer(minLength: 2)
                    // One column wide: only the high fits (spec HT-58).
                    Text(size.columns == 1 ? WeatherService.degrees(day.high)
                         : "\(WeatherService.degrees(day.low)) – \(WeatherService.degrees(day.high))")
                        .font(.notch(size: 11))
                        .monospacedDigit()
                }
            }
            Spacer(minLength: 0)
        }
        .frame(maxHeight: .infinity, alignment: .top)
    }

    private func rain(_ forecast: WeatherForecast) -> some View {
        let next = Self.nextRain(in: forecast.hours, now: Date())
        return HStack(alignment: .bottom, spacing: 10) {
            TileValueView(
                title: "Rain",
                value: next.map { $0.time.formatted(date: .omitted, time: .shortened) } ?? "—",
                detail: next.map { "\($0.rainChance)% chance" } ?? "No rain soon",
                color: next == nil ? .white : Theme.blue
            )
            if size.columns > 1 { rainBars(forecast) }
        }
    }

    /// Wide: the chance of rain for the next twelve hours as bars (spec HT-58).
    private func rainBars(_ forecast: WeatherForecast) -> some View {
        let hours = Array(forecast.hours.filter { $0.time > Date().addingTimeInterval(-3600) }.prefix(12))
        return HStack(alignment: .bottom, spacing: 2) {
            ForEach(hours) { hour in
                RoundedRectangle(cornerRadius: 1.5)
                    .fill(hour.rainChance >= 50 ? Theme.blue : Color.white.opacity(0.25))
                    .frame(height: max(2, CGFloat(hour.rainChance) / 100 * 40))
                    .frame(maxWidth: .infinity)
            }
        }
        .frame(height: 40, alignment: .bottom)
    }

    /// The first hour in the next twelve with at least a 50% chance of rain.
    nonisolated static func nextRain(in hours: [WeatherForecast.Hour], now: Date) -> WeatherForecast.Hour? {
        hours.first { $0.time > now.addingTimeInterval(-3600) && $0.time < now.addingTimeInterval(12 * 3600) && $0.rainChance >= 50 }
    }
}

/// The Notifications and Reminders tiles (spec HT-14).
struct InboxTileContent: View {
    let tile: HomeTile
    let services: HomeTileServices
    let size: TileSize

    var body: some View {
        switch tile {
        case .unread: unread
        case .latest: latest
        case .mail: mail
        case .remindersOpen: openReminders
        default:
            // Two rows tall: a swipe pages between the due ones and the list's tasks (spec HT-76).
            ReminderPagesTileContent(store: services.reminders, tile: tile, size: size)
        }
    }

    private var unread: some View {
        let isWide = size.columns > 1
        let badges = services.badges.visible.prefix(isWide ? 6 : 4)
        return VStack(alignment: .leading, spacing: 4) {
            Text("Unread").font(.notch(size: 10, weight: .medium)).foregroundStyle(.secondary)
            if badges.isEmpty {
                Text("Nothing unread").font(.notch(size: 11)).foregroundStyle(.secondary)
            }
            // Wide: two columns with the apps' names (spec HT-58).
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6, alignment: .leading), count: isWide ? 2 : 1),
                      alignment: .leading, spacing: 4) {
                ForEach(Array(badges), id: \.app.bundleID) { badge in
                    HStack(spacing: 4) {
                        BadgeIconView(icon: badge.app.icon, bundleID: badge.app.bundleID, size: 13)
                        Text(badge.label).font(.notch(size: 11, weight: .semibold)).monospacedDigit()
                        if isWide {
                            Text(badge.app.name).font(.notch(size: 10)).foregroundStyle(.secondary).lineLimit(1)
                        }
                    }
                }
            }
        }
    }

    private var latest: some View {
        let items = services.notifications.recent.prefix(size.rows == 1 ? 2 : size.rows * 3 - 2)
        return VStack(alignment: .leading, spacing: 4) {
            if items.isEmpty {
                TileEmptyView(title: "Notifications", text: "No new notifications")
            }
            ForEach(Array(items), id: \.id) { notification in
                let content = services.notifications.content(for: notification)
                VStack(alignment: .leading, spacing: 0) {
                    Text(content.sender).font(.notch(size: 11, weight: .semibold)).lineLimit(1)
                    Text(content.detail).font(.notch(size: 10)).foregroundStyle(.secondary).lineLimit(1)
                }
            }
            Spacer(minLength: 0)
        }
        .frame(maxHeight: .infinity, alignment: .top)
    }

    private var mail: some View {
        let unread = services.notifications.mail.totalUnread
        let newest = services.notifications.mail.shownAccounts.flatMap(\.messages).max { $0.date < $1.date }
        return HStack(alignment: .bottom, spacing: 10) {
            TileValueView(title: "Mail", value: "\(unread)", detail: unread == 1 ? "unread message" : "unread messages")
            // Wide: the newest unread message (spec HT-58).
            if size.columns > 1, let newest {
                VStack(alignment: .leading, spacing: 1) {
                    Text(newest.sender).font(.notch(size: 11, weight: .semibold)).lineLimit(1)
                    Text(newest.subject).font(.notch(size: 10)).foregroundStyle(.secondary).lineLimit(2)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    private var openReminders: some View {
        let open = services.reminders.open
        let overdue = open.filter { ($0.due ?? .distantFuture) < Date() }.count
        return HStack(alignment: .bottom, spacing: 10) {
            TileValueView(
                title: "Reminders", value: "\(open.count)",
                detail: overdue > 0 ? "\(overdue) overdue" : size.columns > 1 ? "open" : open.first?.title ?? "Nothing open",
                color: overdue > 0 ? Theme.red : .white
            )
            // Wide: the first open ones by name (spec HT-58).
            if size.columns > 1 {
                VStack(alignment: .leading, spacing: 3) {
                    ForEach(Array(open.prefix(3))) { item in
                        Text(item.title).font(.notch(size: 10.5)).lineLimit(1)
                            .foregroundStyle((item.due ?? .distantFuture) < Date() ? Theme.red : .white)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }
}

/// The Notes, Calculator and Clipboard tiles (spec HT-14).
struct TextTileContent: View {
    let tile: HomeTile
    let services: HomeTileServices
    let size: TileSize

    var body: some View {
        switch tile {
        case .latestNote: latestNote
        case .favoriteNotes: FavoriteNotesTile(notes: services.notes, size: size)
        case .todos: todos
        case .quickNote:
            VStack(alignment: .leading, spacing: 8) {
                QuickFieldTile(title: "Quick note", placeholder: "Add to the scratchpad…") { services.notes.addToScratchpad($0) }
                // Large: the latest note under the field (spec HT-58).
                if size.rows > 1 { latestNote }
            }
            .frame(maxHeight: .infinity, alignment: .top)
        case .lastResult: lastResult
        case .keypad: CalculatorKeypadTile()
        case .notepad: CalculatorNotepadTile(store: services.calculator)
        case .lastCopied: lastCopied
        case .cleanLink: CleanLinkTile(clipboard: services.clipboard)
        default: recentClips
        }
    }

    private var latestNote: some View {
        let note = services.notes.latest
        return VStack(alignment: .leading, spacing: 2) {
            Text(note?.name ?? "Notes").font(.notch(size: 11, weight: .semibold)).lineLimit(1)
            // Two rows tall: the note's first lines, not only one (spec HT-58).
            Text(note.map { size.rows > 1 ? Self.firstLines(of: $0.text) : FeaturePreview.line(of: $0.text, fallback: "Empty note") }
                 ?? "No note yet")
                .font(.notch(size: 10))
                .foregroundStyle(.secondary)
                .lineLimit(size.rows > 1 ? size.rows * 6 : 2)
        }
        .frame(maxHeight: .infinity, alignment: size.rows > 1 ? .top : .bottom)
    }

    static func firstLines(of text: String) -> String {
        let lines = text.split(whereSeparator: \.isNewline).map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        return lines.isEmpty ? "Empty note" : lines.prefix(14).joined(separator: "\n")
    }

    /// The open to-dos of the shown note; a tick checks one off there (spec HT-86).
    private var todos: some View {
        let open = services.notes.text.components(separatedBy: "\n").enumerated()
            .filter { Checklist.state(ofLine: $0.element) == false }
            .map { (line: $0.offset, text: String($0.element.dropFirst(Checklist.openPrefix.count))) }
        let shown = Array(open.prefix(size.lines))
        return VStack(alignment: .leading, spacing: 4) {
            Text("To-dos").font(.notch(size: 10, weight: .medium)).foregroundStyle(.secondary)
            if open.isEmpty {
                Text("No open to-dos").font(.notch(size: 11)).foregroundStyle(.secondary)
            }
            ForEach(shown, id: \.text) { item in
                TileCheckRow(text: item.text, color: Color(nsColor: Checklist.accent)) { [notes = services.notes] in
                    // The line again by its text: it may have moved while the tick showed.
                    let lines = notes.text.components(separatedBy: "\n")
                    if let index = lines.firstIndex(of: Checklist.openPrefix + item.text) { notes.checkItem(onLine: index) }
                }
                .transition(.opacity)
            }
            Spacer(minLength: 0)
        }
        .animation(.smooth(duration: 0.3), value: shown.map(\.text))
        .frame(maxHeight: .infinity, alignment: .top)
    }

    private var lastResult: some View {
        let line = FeaturePreview.line(of: services.calculator.text, fallback: "", last: true)
        let result = line.split(separator: "=").last.map { $0.trimmingCharacters(in: .whitespaces) } ?? line
        return HStack(alignment: .bottom) {
            TileValueView(title: line.isEmpty ? "Calculator" : line, value: result.isEmpty ? "—" : result,
                          detail: size.columns > 1 && !line.isEmpty ? "Click the button to copy" : nil)
            if !result.isEmpty {
                Spacer(minLength: 2)
                TileButton(symbol: "doc.on.doc", help: "Copy the result") {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(result, forType: .string)
                }
            }
        }
    }

    private var lastCopied: some View {
        let item = services.clipboard.history.first
        return VStack(alignment: .leading, spacing: 3) {
            Text("Last copied").font(.notch(size: 10, weight: .medium)).foregroundStyle(.secondary)
            Text(item.map { $0.kind == .image ? "Image" : $0.text } ?? "Nothing copied yet")
                .font(.notch(size: 11))
                .lineLimit(size.columns > 1 ? 3 : 2)
            if let item {
                HStack {
                    TileButton(symbol: "doc.on.doc", help: "Copy again") { services.clipboard.copy(item) }
                    if size.columns > 1 {
                        Spacer(minLength: 2)
                        Text(item.date, style: .relative).font(.notch(size: 9)).foregroundStyle(.secondary)
                    }
                }
            }
        }
    }

    private var recentClips: some View {
        let items = services.clipboard.history.prefix(size.rows == 1 ? 3 : size.rows * 4 - 1)
        return VStack(alignment: .leading, spacing: 3) {
            if items.isEmpty {
                TileEmptyView(title: "Clipboard", text: "Nothing copied yet")
            }
            ForEach(Array(items)) { item in
                Button { services.clipboard.copy(item) } label: {
                    TileRow(text: item.kind == .image ? "Image" : item.text.trimmingCharacters(in: .whitespacesAndNewlines)) {
                        Image(systemName: item.kind == .image ? "photo" : "doc.text").font(.system(size: 10))
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            Spacer(minLength: 0)
        }
        .frame(maxHeight: .infinity, alignment: .top)
    }
}

/// A text field on a tile; Enter hands the text over (spec HT-28).
struct QuickFieldTile: View {
    let title: String
    let placeholder: String
    let submit: (String) -> Void

    @State private var text = ""
    @State private var done = false
    @FocusState private var isFocused: Bool
    @Environment(\.pinNotch) private var pinNotch

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(done ? "Done" : title)
                .font(.notch(size: 10, weight: .medium))
                .foregroundStyle(done ? Theme.green : .secondary)
            TextField(placeholder, text: $text)
                .textFieldStyle(.plain)
                .font(.notch(size: 12))
                .padding(.horizontal, 8)
                .frame(height: 26)
                .background(RoundedRectangle(cornerRadius: Theme.Radius.medium, style: .continuous).fill(Theme.selectedFill))
                .focused($isFocused)
                .onChange(of: isFocused) { _, focused in if focused { pinNotch() } }
                .onSubmit(send)
        }
    }

    private func send() {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        submit(trimmed)
        text = ""
        done = true
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(2))
            done = false
        }
    }
}
