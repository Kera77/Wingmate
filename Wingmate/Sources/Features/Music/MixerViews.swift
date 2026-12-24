import AppKit
import SwiftUI

/// The Music module: Player | Mixer tabs (spec AV-1); only the player before macOS 14.2.
struct MusicModuleView: View {
    var service: MusicService
    let isActive: Bool
    @State private var tab = "Player"

    var body: some View {
        if #available(macOS 14.2, *) {
            VStack(spacing: 6) {
                CapsulePicker(items: ["Player", "Mixer"], selection: $tab) { $0 }
                Group {
                    if tab == "Mixer" {
                        MixerList(compact: false).padding(.horizontal, 14)
                    } else {
                        MusicFeatureView(service: service, isActive: isActive)
                    }
                }
                .tabContent(tab)
            }
            .padding(.top, 4)
        } else {
            MusicFeatureView(service: service, isActive: isActive)
        }
    }
}

/// The apps playing sound, each with its own level, mute and output (spec AV-1, AV-3, AV-4);
/// compact under the volume HUD: icon, slider, mute (spec AV-5).
@available(macOS 14.2, *)
struct MixerList: View {
    let compact: Bool
    private var mixer: AudioMixer { .shared }

    var body: some View {
        VStack(spacing: 4) {
            if mixer.rows.isEmpty {
                Text("No app is playing sound")
                    .font(.notch(size: 12, weight: .medium))
                    .foregroundStyle(Color.white.level(0.6))
                    .frame(maxWidth: .infinity, maxHeight: compact ? nil : .infinity)
                    .padding(.vertical, compact ? 8 : 0)
            } else {
                ScrollView {
                    VStack(spacing: 2) {
                        ForEach(mixer.rows) { MixerRow(row: $0, compact: compact) }
                    }
                }
                .scrollIndicators(.never)
            }
            if !compact, !mixer.settings.isEmpty {
                Button("Reset All") { mixer.resetAll() }
                    .buttonStyle(.notch)
                    .font(.notch(size: 11, weight: .semibold))
                    .foregroundStyle(Color.white.level(0.7))
                    .padding(.bottom, 6)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: compact ? nil : .infinity)
        .onAppear { mixer.appeared() }
        .onDisappear { mixer.disappeared() }
    }
}

@available(macOS 14.2, *)
private struct MixerRow: View {
    let row: AudioMixer.Row
    let compact: Bool
    private var mixer: AudioMixer { .shared }

    var body: some View {
        let setting = mixer.setting(row.id)
        HStack(spacing: 8) {
            Image(nsImage: NSRunningApplication.runningApplications(withBundleIdentifier: row.id).first?.icon ?? NSImage())
                .resizable()
                .frame(width: 18, height: 18)
            if !compact {
                Text(row.name)
                    .font(.notch(size: 12, weight: .medium))
                    .lineLimit(1)
                    .frame(width: 96, alignment: .leading)
            }
            Slider(value: Binding(get: { setting.level }, set: { value in mixer.update(row.id) { $0.level = value } }), in: 0...1.5)
                .controlSize(.mini)
                .tint(setting.level > 1 ? .orange : .white)
            Text("\(Int((setting.level * 100).rounded()))%")
                .font(.notch(size: 10, weight: .semibold))
                .monospacedDigit()
                .frame(width: 34, alignment: .trailing)
            Button {
                mixer.update(row.id) { $0.muted.toggle() }
            } label: {
                Image(systemName: setting.muted ? "speaker.slash.fill" : "speaker.wave.2.fill").frame(width: 20)
            }
            .buttonStyle(.notch)
            if !compact { MixerOutputMenu(appID: row.id, current: setting.output) }
        }
        .font(.notch(size: 11, weight: .semibold))
        .foregroundStyle(.white)
        .padding(.horizontal, 6)
        .frame(height: 28)
        .opacity(row.isPlaying ? 1 : 0.45)
        .contextMenu {
            Button(mixer.pinned.contains(row.id) ? "Unpin" : "Pin to Top") { mixer.togglePin(row.id) }
        }
    }
}

@available(macOS 14.2, *)
private struct MixerOutputMenu: View {
    let appID: String
    let current: String?

    var body: some View {
        Menu {
            Button { AudioMixer.shared.update(appID) { $0.output = nil } } label: { checked("System Output", current == nil) }
            ForEach(SoundOutputs.list()) { device in
                let uid = SoundOutputs.uid(of: device.id)
                Button { AudioMixer.shared.update(appID) { $0.output = uid } } label: { checked(device.name, uid == current) }
            }
        } label: {
            Image(systemName: "airplayaudio").foregroundStyle(Color.white.level(current == nil ? 0.6 : 1)).frame(width: 22)
        }
        .menuStyle(.button)
        .buttonStyle(.notch)
        .menuIndicator(.hidden)
        .fixedSize()
    }

    @ViewBuilder private func checked(_ title: String, _ isOn: Bool) -> some View {
        if isOn { Label(title, systemImage: "checkmark") } else { Text(title) }
    }
}

/// The compact Mixer under the volume HUD while the pointer is on it (spec AV-5); the HUD stays
/// while the pointer is on either.
@available(macOS 14.2, *)
@MainActor
final class MixerHUDPanel {
    static let shared = MixerHUDPanel()

    private var panel: NSPanel?
    private var timer: Timer?
    private weak var hud: HUDService?

    /// Called whenever the volume HUD shows.
    func volumeShown(by hud: HUDService) {
        self.hud = hud
        guard timer == nil else { return }
        timer = RepeatingTimer.start(every: 0.1) { [weak self] in self?.tick() }
    }

    private func tick() {
        let pointer = NSEvent.mouseLocation
        guard let screen = NSScreen.screens.first(where: { $0.frame.contains(pointer) }) else { return close() }
        let isOver = Self.hudArea(on: screen).contains(pointer) || panel?.frame.insetBy(dx: -4, dy: -4).contains(pointer) == true
        if isOver {
            hud?.extend()
            if panel == nil { open(on: screen) }
        } else if panel != nil || hud?.display == nil {
            close()
        }
    }

    private func open(on screen: NSScreen) {
        let area = Self.hudArea(on: screen)
        let size = NSSize(width: 300, height: 176)
        let panel = NSPanel(contentRect: NSRect(origin: .zero, size: size), styleMask: [.borderless, .nonactivatingPanel],
                            backing: .buffered, defer: false)
        panel.level = .statusBar
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.contentView = NSHostingView(rootView: MixerList(compact: true)
            .padding(6)
            .frame(width: size.width, height: size.height, alignment: .top)
            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(.black)))
        panel.setFrameOrigin(NSPoint(x: (area.midX - size.width / 2).rounded(), y: area.minY - size.height - 4))
        panel.orderFrontRegardless()
        self.panel = panel
    }

    private func close() {
        panel?.orderOut(nil)
        panel = nil
        if hud?.display == nil {
            timer?.invalidate()
            timer = nil
        }
    }

    /// The closed notch with the HUD's sides (spec H-1).
    static func hudArea(on screen: NSScreen) -> NSRect {
        // On a Mac without a notch the row is only as tall as its thin menu bar (spec D-79).
        let top = NotchController.isNotchlessMac
            ? NotchController.geometry(for: screen).notchSize.height : max(screen.safeAreaInsets.top, 32)
        let left = screen.auxiliaryTopLeftArea?.width ?? 0, right = screen.auxiliaryTopRightArea?.width ?? 0
        let notch = left > 0 && right > 0 ? screen.frame.width - left - right : 180
        let width = notch + 2 * HUDView.sideWidth
        return NSRect(x: screen.frame.midX - width / 2, y: screen.frame.maxY - top, width: width, height: top)
    }
}
