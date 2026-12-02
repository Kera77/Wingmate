import SwiftUI

/// The screenshot modes while the shortcut is held, then, for a recording, the sound bar: both
/// in one view, so the chosen mode's icon and name float up onto the bar (spec SH-1, SH-36).
struct ScreenshotDropDown: View {
    let screenshots: ScreenshotService
    let notchHeight: CGFloat
    @Namespace private var space

    var body: some View {
        if let prompt = screenshots.audioPrompt {
            RecordingPromptView(prompt: prompt, screenshots: screenshots, notchHeight: notchHeight, space: space)
        } else if let choosing = screenshots.choosing {
            NotchChooserBar(
                items: screenshots.settings.modes.map { .init(id: $0.id, symbol: $0.symbol, title: $0.title) },
                chosen: choosing.id, notchHeight: notchHeight, space: space
            )
        }
    }
}

/// The sound bar before a recording (spec SH-36…SH-39): the mode on top, under it the Mac's
/// sound and the microphone as switches and Record.
struct RecordingPromptView: View {
    static let iconID = "recording-mode-icon"
    static let titleID = "recording-mode-title"

    let prompt: RecordingPrompt
    let screenshots: ScreenshotService
    let notchHeight: CGFloat
    let space: Namespace.ID
    /// The buttons come in once the mode has floated up.
    @State private var shown = false

    var body: some View {
        VStack(spacing: 0) {
            Color.clear.frame(height: notchHeight)
            VStack(spacing: 10) {
                HStack(spacing: 7) {
                    Image(symbol: prompt.mode.symbol).font(.notch(size: 18, weight: .medium))
                        .matched(Self.iconID, in: space)
                    Text(prompt.mode.title).font(.notch(size: 12, weight: .semibold)).lineLimit(1)
                        .matched(Self.titleID, in: space)
                }
                .foregroundStyle(.white)
                HStack(spacing: 6) {
                    PromptTile(
                        symbol: prompt.sound.systemAudio ? "speaker.wave.2.fill" : "speaker.slash",
                        title: "Mac Sound", key: "S", style: prompt.sound.systemAudio ? .lit : .unlit,
                        action: screenshots.toggleSystemAudio
                    )
                    microphoneTile
                    PromptTile(symbol: "record.circle.fill", title: "Record", key: "↩", style: .record,
                               action: screenshots.confirmPrompt)
                }
                .opacity(shown ? 1 : 0)
                .offset(y: shown ? 0 : 8)
            }
            .frame(maxHeight: .infinity)
        }
        .onAppear { withAnimation(Motion.quick.delay(0.12)) { shown = true } }
    }

    /// Without the permission it offers the settings instead (spec SH-39).
    private var microphoneTile: some View {
        let denied = MicrophoneAccess.status == .denied
        let isOn = prompt.sound.microphone && !denied
        return PromptTile(
            symbol: denied ? "mic.slash" : isOn ? "mic.fill" : "mic.slash",
            title: denied ? "Allow in Settings" : "Microphone", key: "M", style: isOn ? .lit : .unlit,
            action: screenshots.toggleMicrophone
        )
    }
}

/// One button of the sound bar, like a mode of the chooser: lit white when on (spec SH-36).
private struct PromptTile: View {
    enum Style { case lit, unlit, record }

    let symbol: String
    let title: String
    let key: String
    let style: Style
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 5) {
                Image(systemName: symbol).font(.notch(size: 17, weight: .medium))
                    .contentTransition(.symbolEffect(.replace))
                Text(title).font(.notch(size: 10, weight: .semibold)).lineLimit(1).minimumScaleFactor(0.75)
            }
            .foregroundStyle(style == .lit ? Color.black : style == .record ? Color.white : Color.white.level(0.75))
            .frame(width: 96, height: 54)
            .background(RoundedRectangle(cornerRadius: AppleStyle.corner(10), style: .continuous).fill(fill))
            .overlay(alignment: .topTrailing) {
                Text(key)
                    .font(.notch(size: 9, weight: .semibold))
                    .foregroundStyle(style == .lit ? Color.black.opacity(0.4) : Color.white.level(0.4))
                    .padding(.top, 5)
                    .padding(.trailing, 7)
            }
            .contentShape(RoundedRectangle(cornerRadius: AppleStyle.corner(10), style: .continuous))
        }
        .buttonStyle(.notch)
        .animation(Motion.quick, value: style)
        .accessibilityLabel(title)
        .accessibilityValue(style == .record ? "" : style == .lit ? "On" : "Off")
    }

    private var fill: Color {
        switch style {
        case .lit: .white
        case .unlit: Theme.fill
        case .record: Theme.red
        }
    }
}

extension View {
    /// A matched geometry effect only when there is an id and a namespace (spec SH-36).
    @ViewBuilder func matched(_ id: String?, in space: Namespace.ID?) -> some View {
        if let id, let space { matchedGeometryEffect(id: id, in: space) } else { self }
    }
}
