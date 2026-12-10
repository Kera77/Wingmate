import Foundation

/// The services added after the Vorssaint comparison: watched areas, Copilot and Cursor, window snapping, the Mixer.
enum ExtraServices {
    @MainActor
    static func start(notices: NoticeService) {
        ScreenWatchService.shared.announce = { [notices] in notices.show($0) }
        OtherAgentService.shared.announce = { [notices] in notices.show($0) }
        OtherAgentService.shared.start()
        // The Dev window leaves these to the Wingmate in the notch (spec U-15).
        guard !AppInfo.isDevWindow else { return }
        WindowSnapper.shared.start()
        if #available(macOS 14.2, *) { AudioMixer.shared.start() }
    }
}
