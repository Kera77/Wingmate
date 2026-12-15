import AppKit
import SwiftUI

/// Sizes of the switcher's three views (spec AS-5), so the notch opens exactly as far as needed.
enum SwitcherLayout {
    static let spacing: CGFloat = 10
    static let padding: CGFloat = 16

    nonisolated static func tile(_ style: SwitcherStyle, scale: CGFloat) -> CGSize {
        switch style {
        case .icons: CGSize(width: 76 * scale, height: 76 * scale + 22)
        case .thumbnails: CGSize(width: 190 * scale, height: 120 * scale + 30)
        case .titles: CGSize(width: 420 * scale, height: 30 * scale)
        }
    }

    /// The chosen entry is drawn larger, never scaled: a scaled layer turns blurry (spec AS-31).
    nonisolated static func textGrowth(_ isSelected: Bool) -> CGFloat { isSelected ? 1.05 : 1 }

    /// A chosen entry's side, about 5 % longer; by an even number of points, so it stays centred on whole points.
    nonisolated static func grown(_ side: CGFloat, _ isSelected: Bool) -> CGFloat {
        isSelected ? side + 2 * (side * 0.025).whole : side
    }

    /// Tiles in a row, at most what fits in `maxWidth`.
    nonisolated static func columns(count: Int, style: SwitcherStyle, scale: CGFloat, maxWidth: CGFloat) -> Int {
        guard style != .titles else { return 1 }
        let tile = tile(style, scale: scale).width
        let fitting = max(Int((maxWidth - 2 * padding + spacing) / (tile + spacing)), 1)
        return max(min(count, fitting), 1)
    }

    /// The panel's size under the notch; rows beyond the screen scroll.
    /// - Parameter room: the largest size the panel may take (the screen, less a margin).
    nonisolated static func size(count: Int, style: SwitcherStyle, scale: CGFloat, notchHeight: CGFloat, room: CGSize) -> CGSize {
        let maxWidth = room.width
        let maxHeight = room.height
        let tile = tile(style, scale: scale)
        let columns = columns(count: count, style: style, scale: scale, maxWidth: maxWidth)
        let rows = Int(ceil(Double(max(count, 1)) / Double(columns)))
        let width = CGFloat(columns) * tile.width + CGFloat(columns - 1) * spacing + 2 * padding
        let height = notchHeight + padding + CGFloat(rows) * tile.height + CGFloat(rows - 1) * spacing + padding
        return CGSize(width: max(width, 320), height: min(height, maxHeight))
    }
}

/// The windows in the notch (spec AS-5, AS-6): thumbnails, app icons or titles; the chosen one
/// highlighted; hovering chooses, a click switches.
struct SwitcherView: View {
    var switcher: SwitcherController
    var settings: SwitcherSettings
    let notchHeight: CGFloat
    let width: CGFloat

    private var scale: CGFloat { settings.size.scale }
    /// The highlight slides from one entry to the next (spec AS-5b).
    @Namespace private var highlight

    var body: some View {
        let columns = SwitcherLayout.columns(
            count: switcher.items.count, style: settings.style, scale: scale, maxWidth: width
        )
        let tile = SwitcherLayout.tile(settings.style, scale: scale)
        VStack(spacing: 0) {
            Color.clear.frame(height: notchHeight)
            ScrollViewReader { proxy in
                ScrollView(.vertical) {
                    LazyVGrid(
                        columns: Array(repeating: GridItem(.fixed(tile.width), spacing: SwitcherLayout.spacing), count: columns),
                        spacing: SwitcherLayout.spacing
                    ) {
                        ForEach(Array(switcher.items.enumerated()), id: \.element.id) { index, item in
                            entry(item, isSelected: index == switcher.selection)
                                .growing(index == switcher.selection, tile: tile)
                                .frame(width: tile.width, height: tile.height)
                                .id(item.id)
                                .contentShape(Rectangle())
                                .onHover { if $0 { switcher.choose(index) } }
                                .onTapGesture { switcher.pick(index) }
                        }
                    }
                    .padding(SwitcherLayout.padding)
                    .animation(Motion.quick, value: switcher.selection)
                }
                .scrollIndicators(.never)
                .onChange(of: switcher.selection) { _, _ in
                    if let item = switcher.selected { proxy.scrollTo(item.id) }
                }
            }
        }
    }

    @ViewBuilder private func entry(_ item: SwitcherItem, isSelected: Bool) -> some View {
        let shape = RoundedRectangle(cornerRadius: AppleStyle.corner(12) * scale, style: .continuous)
        Group {
            switch settings.style {
            case .icons: iconEntry(item, isSelected: isSelected)
            case .thumbnails: thumbnailEntry(item, isSelected: isSelected)
            case .titles: titleEntry(item, isSelected: isSelected)
            }
        }
        .background {
            if isSelected {
                shape.fill(Color.white.level(0.18))
                    .overlay(shape.strokeBorder(Theme.blue, lineWidth: 2))
                    .matchedGeometryEffect(id: "selection", in: highlight)
            }
        }
    }

    private func appIcon(_ item: SwitcherItem) -> NSImage {
        AppIconCache.icon(pid: item.pid)
    }

    private func iconEntry(_ item: SwitcherItem, isSelected: Bool) -> some View {
        let side = SwitcherLayout.grown((60 * scale).whole, isSelected)
        return VStack(spacing: 4) {
            Image(nsImage: appIcon(item)).resizable().scaledToFit()
                .frame(width: side, height: side)
                .opacity(item.isMinimized ? 0.55 : 1)
            Text(isSelected ? item.label : item.appName)
                .font(.notch(size: 10 * SwitcherLayout.textGrowth(isSelected), weight: .medium))
                .foregroundStyle(.white)
                .lineLimit(1)
        }
        .padding(6)
    }

    private func thumbnailEntry(_ item: SwitcherItem, isSelected: Bool) -> some View {
        let side = SwitcherLayout.grown((52 * scale).whole, isSelected)
        return VStack(spacing: 4) {
            ZStack {
                RoundedRectangle(cornerRadius: AppleStyle.corner(8), style: .continuous).fill(Color.white.level(0.06))
                if let preview = switcher.previews[item.windowID] {
                    Image(nsImage: preview).resizable().scaledToFit()
                        .clipShape(RoundedRectangle(cornerRadius: AppleStyle.corner(6), style: .continuous))
                } else {
                    // Without previews (off, or no permission): the app's icon (spec AS-7).
                    Image(nsImage: appIcon(item)).resizable().scaledToFit().frame(width: side, height: side)
                }
            }
            .frame(maxHeight: .infinity)
            HStack(spacing: 5) {
                Image(nsImage: appIcon(item)).resizable().scaledToFit().frame(width: 14, height: 14)
                Text(item.label)
                    .font(.notch(size: 11 * SwitcherLayout.textGrowth(isSelected), weight: .medium))
                    .foregroundStyle(.white)
                    .lineLimit(1)
            }
        }
        .padding(6)
    }

    private func titleEntry(_ item: SwitcherItem, isSelected: Bool) -> some View {
        let side = SwitcherLayout.grown((18 * scale).whole, isSelected)
        let growth = SwitcherLayout.textGrowth(isSelected)
        return HStack(spacing: 8) {
            Image(nsImage: appIcon(item)).resizable().scaledToFit().frame(width: side, height: side)
            Text(item.label)
                .font(.notch(size: 12 * scale * growth, weight: .medium))
                .foregroundStyle(.white)
                .lineLimit(1)
            Spacer(minLength: 6)
            if item.label != item.appName {
                Text(item.appName).font(.notch(size: 10 * growth)).foregroundStyle(Color.white.level(0.45)).lineLimit(1)
            }
        }
        .padding(.horizontal, 10)
    }
}

extension View {
    /// Lets a chosen entry reach a little over its tile on every side (spec AS-31).
    func growing(_ isSelected: Bool, tile: CGSize) -> some View {
        padding(.horizontal, (tile.width - SwitcherLayout.grown(tile.width, isSelected)) / 2)
            .padding(.vertical, (tile.height - SwitcherLayout.grown(tile.height, isSelected)) / 2)
    }
}

/// The switcher in the notch, always built and only faded in: the first opening, also after a long
/// idle time, has nothing left to build while it drops down (spec AS-30).
struct SwitcherPage: View {
    var switcher: SwitcherController
    var model: NotchViewModel

    var body: some View {
        let isShown = model.showsWindowSwitcher
        if switcher.settings.isOn || isShown {
            let size = isShown ? model.openSize : model.fittingSize(of: switcher)
            SwitcherView(
                switcher: switcher, settings: switcher.settings, notchHeight: model.geometry.notchSize.height, width: size.width
            )
            .frame(width: size.width, height: size.height)
            .opacity(isShown ? 1 : 0)
            .allowsHitTesting(isShown)
            .accessibilityHidden(!isShown)
            // Unseen it takes no room, so the closed notch's own row stays where it is.
            .frame(width: isShown ? nil : 0, height: isShown ? nil : 0, alignment: .top)
        }
    }
}

extension NotchViewModel {
    /// The windows, not the module switcher, and nothing over them.
    var showsWindowSwitcher: Bool {
        isShowingSwitcher && !showsModuleSwitcher && !showsTour && whatsNew.isEmpty && editor == nil
    }

    func fittingSize(of switcher: SwitcherController) -> CGSize {
        SwitcherLayout.size(
            count: switcher.items.count, style: switcher.settings.style, scale: switcher.settings.size.scale,
            notchHeight: geometry.notchSize.height, room: geometry.windowSize
        )
    }
}

/// The switcher's app icons, loaded and drawn once ahead of time, so the list never waits for
/// them, not even after a long idle time (spec AS-23).
@MainActor
enum AppIconCache {
    private static var icons: [pid_t: NSImage] = [:]
    private static var observers: [NSObjectProtocol] = []

    /// The running apps' icons now, a new app's when it launches; a quit app's go (spec AS-23).
    static func startWarming() {
        guard observers.isEmpty else { return }
        warmRunning()
        let center = NSWorkspace.shared.notificationCenter
        observers.append(center.addObserver(forName: NSWorkspace.didLaunchApplicationNotification, object: nil, queue: .main) { _ in
            MainActor.assumeIsolated { warmRunning() }
        })
        observers.append(center.addObserver(forName: NSWorkspace.didTerminateApplicationNotification, object: nil, queue: .main) { note in
            let pid = (note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication)?.processIdentifier
            MainActor.assumeIsolated { if let pid { forget(pid: pid) } }
        })
    }

    private static func warmRunning() {
        warm(NSWorkspace.shared.runningApplications.filter { $0.activationPolicy == .regular }.map(\.processIdentifier))
    }

    static func icon(pid: pid_t) -> NSImage {
        if let icon = icons[pid] { return icon }
        let icon = NSRunningApplication(processIdentifier: pid)?.icon ?? NSWorkspace.shared.icon(for: .application)
        // Drawn once now, not while the switcher drops down.
        var rect = NSRect(x: 0, y: 0, width: 64, height: 64)
        _ = icon.cgImage(forProposedRect: &rect, context: nil, hints: nil)
        if icons.count > 300 { icons.removeAll() }
        icons[pid] = icon
        return icon
    }

    /// A quit app's icon goes; its process id may come back for another app.
    static func forget(pid: pid_t) {
        icons[pid] = nil
    }

    /// Loads the icons of the apps the switcher may list.
    static func warm(_ pids: [pid_t]) {
        for pid in pids { _ = icon(pid: pid) }
    }
}
