import SwiftUI

/// The Keep Awake cup in the top row (spec KA-1, KA-3, KA-5, KA-13, KA-14): filled grey while off,
/// blue while on; a click (or right-click) drops down the lengths, and Turn Off while on.
struct KeepAwakeButton: View {
    var keepAwake: KeepAwake = .shared
    @State private var anchor = MenuAnchor()

    var body: some View {
        TimelineView(.periodic(from: .now, by: 30)) { context in
            Button {
                KeepAwakeMenuBuilder().popUp(below: anchor.view)
            } label: {
                Image(systemName: "cup.and.saucer.fill")
                    .font(.notch(size: 12, weight: .semibold))
                    .frame(width: TrailingControlsMetrics.buttonWidth, height: 22)
                    .foregroundStyle(keepAwake.isOn ? ClaudeUsageView.blue : Color.white.level(0.45))
                    .contentShape(Rectangle())
            }
            .buttonStyle(.notch)
            .notchHover(.capsule)
            .contextMenu { KeepAwakeMenuItems(keepAwake: keepAwake) }
            .background(MenuAnchorView(anchor: anchor))
            .help(Self.tooltip(keepAwake, now: context.date))
            .accessibilityLabel(Self.tooltip(keepAwake, now: context.date))
        }
    }

    static func tooltip(_ keepAwake: KeepAwake, now: Date) -> String {
        guard keepAwake.isOn else { return "Keep Awake" }
        if let until = keepAwake.until { return "Keep Awake · \(KeepAwakeLength.remaining(until.timeIntervalSince(now))) left" }
        if keepAwake.length == .untilSessionsEnd { return "Keep Awake · until Claude is done" }
        return keepAwake.untilTimerEnds ? "Keep Awake · until a timer ends" : "Keep Awake · on"
    }
}
