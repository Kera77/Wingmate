import SwiftUI

/// The System module's Screen Time tab (spec SY-21…SY-26): the total with its hours or days and the counts
/// on the left, what the time went to on the right.
struct ScreenTimeFeatureView: View {
    var service: ScreenTimeService = .shared
    let isActive: Bool
    @State private var width: CGFloat = 720
    @AppStorage("screenTimePeriod") private var period = ScreenTimePeriod.today
    @AppStorage("screenTimeList") private var list = ScreenTimeList.apps

    var body: some View {
        Group {
            switch service.result {
            case nil: ProgressView().controlSize(.small).frame(maxWidth: .infinity, maxHeight: .infinity)
            case .failure(let error): empty(error)
            case .success: if let summary = service.summary(period) { content(summary) }
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .readWidth($width)
        .task(id: isActive) {
            while isActive, !Task.isCancelled {
                await service.refreshIfStale()
                // Without access it looks again soon, so a grant shows by itself.
                var wait = ScreenTimeService.interval
                if case .failure = service.result { wait = 5 }
                try? await Task.sleep(for: .seconds(wait))
            }
        }
    }

    @ViewBuilder private func empty(_ error: ScreenTimeError) -> some View {
        switch error {
        case .noAccess:
            EmptyStateView(
                symbol: "hourglass", text: "Screen Time needs Full Disk Access to be read", actionTitle: "Open System Settings"
            ) { if let url = Permission.fullDiskAccess.settingsURL { NSWorkspace.shared.open(url) } }
        case .noData:
            EmptyStateView(
                symbol: "hourglass", text: "Nothing recorded yet. Turn on App & Website Activity in Screen Time",
                actionTitle: "Open System Settings", action: ScreenTimeService.openSystemSettings
            )
        case .layout:
            EmptyStateView(symbol: "hourglass", text: "This macOS version keeps Screen Time in a form Wingmate can't read yet")
        }
    }

    private func content(_ summary: ScreenTimeSummary) -> some View {
        // The list picked last may not be recorded on this macOS.
        let list = lists(summary).contains(list) ? list : .apps
        return HStack(alignment: .top, spacing: 16) {
            VStack(alignment: .leading, spacing: 10) {
                CapsulePicker(items: ScreenTimePeriod.allCases, selection: $period, title: \.title)
                total(summary)
                ScreenTimeBars(bars: summary.bars, isWeek: period == .week)
                    .frame(minHeight: 40, maxHeight: .infinity)
                counts(summary)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            VStack(alignment: .leading, spacing: 8) {
                CapsulePicker(
                    items: lists(summary), selection: Binding { list } set: { self.list = $0 }, title: \.title
                )
                entries(summary, in: list)
            }
            .frame(width: Responsive.share(0.5, of: width, in: 250...520), alignment: .topLeading)
            .frame(maxHeight: .infinity, alignment: .top)
        }
    }

    private func total(_ summary: ScreenTimeSummary) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(ScreenTimeSummary.time(summary.total))
                .font(.notch(size: 22, weight: .bold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(.white)
            if period == .week {
                Text("\(ScreenTimeSummary.time(summary.total / Double(summary.usedDays))) a day")
                    .font(.notch(size: 11))
                    .foregroundStyle(Color.white.level(0.6))
            }
        }
        .lineLimit(1)
    }

    /// Only what macOS recorded (spec SY-24).
    private func counts(_ summary: ScreenTimeSummary) -> some View {
        HStack(alignment: .top, spacing: 14) {
            if let pickups = summary.pickups { count("Pickups", "\(pickups)") }
            if let first = summary.firstPickup { count("First pickup", first.formatted(date: .omitted, time: .shortened)) }
            if let notifications = summary.notificationCount { count("Notifications", "\(notifications)") }
            if let longest = summary.longestSession { count("Longest use", ScreenTimeSummary.time(longest)) }
        }
        .lineLimit(1)
    }

    private func count(_ title: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(value).font(.notch(size: 13, weight: .semibold, design: .rounded)).monospacedDigit().foregroundStyle(.white)
            Text(title).font(.notch(size: 10)).foregroundStyle(Color.white.level(0.5))
        }
    }

    private func lists(_ summary: ScreenTimeSummary) -> [ScreenTimeList] {
        ScreenTimeList.allCases.filter {
            switch $0 {
            case .apps, .websites: true
            case .categories: !summary.categories.isEmpty
            case .notifications: summary.notificationCount != nil
            }
        }
    }

    @ViewBuilder private func entries(_ summary: ScreenTimeSummary, in list: ScreenTimeList) -> some View {
        let entries = list.entries(summary)
        if entries.isEmpty {
            Text("Nothing here")
                .font(.notch(size: 12))
                .foregroundStyle(Color.white.level(0.5))
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            let top = entries[0].amount
            ScrollView(.vertical) {
                LazyVStack(spacing: 7) {
                    ForEach(entries) { entry in ScreenTimeRow(entry: entry, list: list, share: entry.amount / top) }
                }
            }
            .scrollIndicators(.never)
            .tabContent(list)
        }
    }
}

/// What the list shows (spec SY-25).
enum ScreenTimeList: String, CaseIterable, Sendable {
    case apps, websites, categories, notifications

    var title: String { rawValue.capitalized }

    func entries(_ summary: ScreenTimeSummary) -> [ScreenTimeSummary.Entry] {
        switch self {
        case .apps: summary.apps
        case .websites: summary.websites
        case .categories: summary.categories
        case .notifications: summary.notifications
        }
    }
}

private struct ScreenTimeRow: View {
    let entry: ScreenTimeSummary.Entry
    let list: ScreenTimeList
    let share: Double

    var body: some View {
        HStack(spacing: 8) {
            if list == .apps || list == .notifications {
                if let icon = BadgeIconCache.appIcon(bundleID: entry.id) {
                    Image(nsImage: icon).resizable().frame(width: 18, height: 18)
                } else {
                    Image(systemName: "app.fill").frame(width: 18, height: 18).foregroundStyle(Color.white.level(0.4))
                }
            }
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(title).truncationMode(.middle)
                    Spacer(minLength: 4)
                    Text(list == .notifications ? "\(Int(entry.amount))" : ScreenTimeSummary.time(entry.amount))
                        .monospacedDigit()
                        .foregroundStyle(Color.white.level(0.7))
                }
                .font(.notch(size: 11.5, weight: .medium))
                .lineLimit(1)
                StatsBar(fraction: share, color: Theme.blue)
            }
        }
        .foregroundStyle(.white)
        .accessibilityElement(children: .combine)
    }

    private var title: String {
        list == .apps || list == .notifications ? MusicPlayerSettings.name(of: entry.id) : entry.id
    }
}

/// A bar per hour or per day (spec SY-23).
private struct ScreenTimeBars: View {
    let bars: [ScreenTimeSummary.Bar]
    let isWeek: Bool

    var body: some View {
        let top = max(bars.map(\.seconds).max() ?? 0, 1)
        HStack(alignment: .bottom, spacing: isWeek ? 8 : 2) {
            ForEach(Array(bars.enumerated()), id: \.element.id) { index, bar in
                VStack(spacing: 3) {
                    GeometryReader { proxy in
                        RoundedRectangle(cornerRadius: 2, style: .continuous)
                            .fill(bar.seconds > 0 ? Theme.blue : Color.white.level(0.12))
                            .frame(height: max((proxy.size.height * bar.seconds / top).rounded(), 2))
                            .frame(maxHeight: .infinity, alignment: .bottom)
                    }
                    Text(label(index, bar.start))
                        .font(.notch(size: 9))
                        .foregroundStyle(Color.white.level(0.5))
                        .fixedSize()
                        .frame(width: 0, height: 11)
                }
                .frame(maxWidth: .infinity)
                .help(bar.start.formatted(isWeek ? .dateTime.weekday(.wide) : .dateTime.hour())
                    + ": " + ScreenTimeSummary.time(bar.seconds))
            }
        }
    }

    /// Every day, or every sixth hour.
    private func label(_ index: Int, _ start: Date) -> String {
        if isWeek { return start.formatted(.dateTime.weekday(.abbreviated)) }
        return index.isMultiple(of: 6) ? start.formatted(.dateTime.hour()) : ""
    }
}

/// The Home tile: today's time, and the apps it went to (spec SY-21).
struct ScreenTimeTileContent: View {
    var service: ScreenTimeService = .shared
    let size: TileSize

    var body: some View {
        Group {
            if let summary = service.summary(.today) {
                HStack(alignment: .top, spacing: 12) {
                    TileValueView(title: "Screen Time", value: ScreenTimeSummary.time(summary.total), detail: "Today")
                    if size.columns > 1 {
                        VStack(spacing: 3) {
                            ForEach(summary.apps.prefix(size.lines)) { app in
                                TileRow(text: MusicPlayerSettings.name(of: app.id), note: ScreenTimeSummary.time(app.amount)) {
                                    EmptyView()
                                }
                            }
                        }
                        .frame(maxWidth: .infinity)
                    }
                }
            } else {
                TileEmptyView(title: "Screen Time", text: "Open for details")
            }
        }
        .task {
            while !Task.isCancelled {
                await service.refreshIfStale()
                try? await Task.sleep(for: .seconds(ScreenTimeService.interval))
            }
        }
    }
}
