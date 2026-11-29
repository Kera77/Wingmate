import SwiftUI

/// The Keep Awake cup in the top row (spec KA-1…KA-3, KA-5): a click turns it on for the last
/// length or off; right-click or a long press opens the lengths.
struct KeepAwakeButton: View {
    var keepAwake: KeepAwake = .shared
    @State private var anchor = MenuAnchor()
    /// A long press opened the menu: the click that follows it does not toggle.
    @State private var heldOpen = false

    var body: some View {
        TimelineView(.periodic(from: .now, by: 30)) { context in
            Button {
                if heldOpen { return }
                keepAwake.toggle()
            } label: {
                Image(systemName: keepAwake.isOn ? "cup.and.saucer.fill" : "cup.and.saucer")
                    .font(.notch(size: 12, weight: .semibold))
                    .frame(width: TrailingControlsMetrics.buttonWidth, height: 22)
                    .foregroundStyle(keepAwake.isOn ? ClaudeUsageView.blue : Color.white.level(0.45))
                    .contentShape(Rectangle())
            }
            .buttonStyle(.notch)
            .simultaneousGesture(
                LongPressGesture(minimumDuration: 0.5).onEnded { _ in
                    heldOpen = true
                    KeepAwakeMenuBuilder().popUp(below: anchor.view)
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { heldOpen = false }
                }
            )
            .contextMenu { KeepAwakeMenuItems(keepAwake: keepAwake) }
            .background(MenuAnchorView(anchor: anchor))
            .help(Self.tooltip(keepAwake, now: context.date))
            .accessibilityLabel(Self.tooltip(keepAwake, now: context.date))
        }
    }

    static func tooltip(_ keepAwake: KeepAwake, now: Date) -> String {
        guard keepAwake.isOn else { return "Keep Awake (right-click for how long)" }
        if let until = keepAwake.until { return "Keep Awake · \(KeepAwakeLength.remaining(until.timeIntervalSince(now))) left" }
        return keepAwake.untilTimerEnds ? "Keep Awake · until a timer ends" : "Keep Awake · on"
    }
}
