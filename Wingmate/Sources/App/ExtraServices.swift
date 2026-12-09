import Foundation

/// The services added after the Vorssaint comparison: watched areas, Copilot and Cursor, window snapping, the Mixer.
enum ExtraServices {
    @MainActor
    static func start(notices: NoticeService) {
        ScreenWatchService.shared.announce = { [notices] in notices.show($0) }
        OtherAgentService.shared.announce = { [notices] in notices.show($0) }
        OtherAgentService.shared.start()
        WindowSnapper.shared.start()
        if #available(macOS 14.2, *) { AudioMixer.shared.start() }
    }
}
