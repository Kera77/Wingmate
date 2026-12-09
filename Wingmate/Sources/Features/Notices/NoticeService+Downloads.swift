import Foundation

extension NoticeService {
    /// A finished download, unless something more important stands there; it goes by itself.
    func showDownload(_ file: URL) {
        if let notice, notice.download == nil, notice.progress == nil { return }
        let shown = StickyNotice.downloaded(file)
        guard popsUp(shown) else { return }
        notice = shown
        RecentNotice.shared.note(.tray, file: file, id: "download:" + file.path)
        downloadExpiry?.cancel()
        downloadExpiry = Task { [weak self] in
            await PeekHover.shared.wait(.notice, seconds: Self.downloadStays)
            guard !Task.isCancelled, let self else { return }
            self.remove(shown)
        }
    }

    /// Running downloads stand beside the notch while nothing else does; nil takes them away (spec FT-21).
    func showDownloadProgress(_ summary: DownloadProgress.Summary?) {
        guard let summary else {
            if let notice, notice.progress != nil { remove(notice) }
            return
        }
        if let notice, notice.progress == nil { return }
        let shown = StickyNotice.downloading(summary)
        guard !OnboardingController.isRunning, level(.downloadProgress) == .popUp else { return }
        notice = shown
    }
}
