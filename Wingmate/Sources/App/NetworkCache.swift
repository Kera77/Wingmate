import AppKit

/// Replies from the network stay in memory (spec C-14). The system's own cache wrote every request and
/// reply to disk: the Beeper and Claude sign-in tokens in the headers, and chats in the replies.
enum NetworkCache {
    /// Before the first request; also deletes what earlier versions left on disk.
    static func keepInMemory(identifier: String? = Bundle.main.bundleIdentifier) {
        URLCache.shared = URLCache(memoryCapacity: 8_000_000, diskCapacity: 0)
        guard let identifier, let caches = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first else { return }
        deleteStored(in: caches.appendingPathComponent(identifier))
    }

    static func deleteStored(in folder: URL) {
        for name in ["Cache.db", "Cache.db-shm", "Cache.db-wal", "fsCachedData"] {
            try? FileManager.default.removeItem(at: folder.appendingPathComponent(name))
        }
    }
}

extension AppDelegate {
    /// Before anything reaches for the network or writes a log line.
    @objc func applicationWillFinishLaunching(_ notification: Notification) {
        NetworkCache.keepInMemory()
        DiagnosticsLog.cleanUp()
    }
}
