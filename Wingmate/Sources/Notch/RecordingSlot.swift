import SwiftUI

/// A red dot and the time recorded so far (spec SH-5). Hovered, the dot grows into a red
/// circle with a white square that stops the recording, like the iPhone's (spec SH-5b).
struct RecordingSlot: View {
    static let soundIconWidth: CGFloat = 11

    let since: Date
    var sound = RecordingSound(systemAudio: false, microphone: false)
    let now: Date
    var isHovered = false
    var stop: () -> Void = {}

    var body: some View {
        let seconds = max(Int(now.timeIntervalSince(since)), 0)
        HStack(spacing: 4) {
            Button(action: stop) {
                ZStack {
                    Circle().fill(Theme.red)
                        .frame(width: isHovered ? 18 : 7, height: isHovered ? 18 : 7)
                    RoundedRectangle(cornerRadius: AppleStyle.corner(1.5), style: .continuous)
                        .fill(Color.white)
                        .frame(width: 6, height: 6)
                        .scaleEffect(isHovered ? 1 : 0.01)
                        .opacity(isHovered ? 1 : 0)
                }
                .frame(width: 18, height: 18)
                .contentShape(Circle())
            }
            .buttonStyle(.notch)
            .notchHover(.circle)
            .help("Stop recording")
            .accessibilityLabel("Stop recording")
            Text(seconds >= 3600
                ? String(format: "%d:%02d:%02d", seconds / 3600, seconds / 60 % 60, seconds % 60)
                : String(format: "%d:%02d", seconds / 60, seconds % 60))
                .font(.notch(size: 11, weight: .semibold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(.white)
            // What else is recorded (spec SH-38).
            if sound.systemAudio { soundIcon("speaker.wave.2.fill", label: "Recording the Mac's sound") }
            if sound.microphone { soundIcon("mic.fill", label: "Recording the microphone") }
        }
        .animation(Motion.quick, value: isHovered)
        .fixedSize()
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

extension RecordingSlot {
    private func soundIcon(_ symbol: String, label: String) -> some View {
        Image(systemName: symbol)
            .font(.notch(size: 9, weight: .semibold))
            .foregroundStyle(Color.white.level(0.7))
            .frame(width: Self.soundIconWidth)
            .padding(.leading, -1)
            .accessibilityLabel(label)
    }
}
