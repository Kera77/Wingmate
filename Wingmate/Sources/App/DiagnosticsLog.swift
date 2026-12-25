import Foundation

/// Small log files in ~/Library/Logs/Wingmate, for troubleshooting. Writes run one at a time on a
/// background queue, so callers on any thread never wait for the disk and no line is lost.
enum DiagnosticsLog {
    private static let queue = DispatchQueue(label: "Wingmate.DiagnosticsLog", qos: .utility)
    /// The lines of each appended log, read from disk once; only touched on `queue`.
    nonisolated(unsafe) private static var cache: [String: [String]] = [:]

    static var directory: URL {
        // The Dev build keeps its own: two apps rewriting one file lost each other's lines (spec U-21).
        let folder = AppInfo.isDevBuild ? "Library/Logs/Wingmate Dev" : "Library/Logs/Wingmate"
        return FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(folder)
    }

    /// Every line passes here on its way to disk: the home folder as "~", no e-mail address, no link past
    /// its host, and no name an error message quotes (“Invoice.pdf” couldn’t be saved) (spec C-15).
    nonisolated static func scrubbed(_ text: String, home: String = NSHomeDirectory()) -> String {
        let short = home.count > 1 ? text.replacingOccurrences(of: home, with: "~") : text
        return [
            (#"(https?://)(?:[^\s/@]*@)?([^\s/?#]+)[/?#]\S*"#, "$1$2/…"),
            (#"[“„][^“”\n]*”"#, "“…”"),
            (#"/Users/[^/\s]+"#, "~")
        ].reduce(withoutAddresses(short)) {
            $0.replacingOccurrences(of: $1.0, with: $1.1, options: .regularExpression)
        }
    }

    /// Lines earlier versions wrote are scrubbed too, and temporary files of interrupted writes go.
    static func cleanUp() {
        queue.async {
            for name in (try? FileManager.default.contentsOfDirectory(atPath: directory.path)) ?? [] {
                let url = directory.appendingPathComponent(name)
                if name.contains(".log.sb-") {
                    try? FileManager.default.removeItem(at: url)
                } else if name.hasSuffix(".log"), let text = try? String(contentsOf: url, encoding: .utf8), scrubbed(text) != text {
                    try? scrubbed(text).write(to: url, atomically: true, encoding: .utf8)
                }
            }
        }
    }

    /// Replaces the log's text.
    static func write(_ name: String, _ text: String) {
        let stamped = "\(Date().formatted(.iso8601)) Wingmate \(AppInfo.version) (\(AppInfo.build))\n\(scrubbed(text))\n"
        queue.async {
            cache[name] = nil
            try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            try? stamped.write(to: directory.appendingPathComponent("\(name).log"), atomically: true, encoding: .utf8)
        }
    }

    /// Adds a line, keeping the last `limit` lines.
    static func append(_ name: String, _ line: String, limit: Int = 200) {
        let stamped = "\(Date().formatted(.iso8601)) \(scrubbed(line))"
        queue.async {
            let url = directory.appendingPathComponent("\(name).log")
            var lines = cache[name] ?? {
                try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
                let existing = (try? String(contentsOf: url, encoding: .utf8)) ?? ""
                return existing.split(separator: "\n", omittingEmptySubsequences: true).map(String.init)
            }()
            lines.append(stamped)
            lines = Array(lines.suffix(limit))
            cache[name] = lines
            try? (lines.joined(separator: "\n") + "\n").write(to: url, atomically: true, encoding: .utf8)
        }
    }

    /// Deletes a log that still has lines an earlier version wrote with content.
    static func remove(_ name: String, ifContaining marker: String) {
        queue.async {
            let url = directory.appendingPathComponent("\(name).log")
            guard let text = try? String(contentsOf: url, encoding: .utf8), text.contains(marker) else { return }
            cache[name] = nil
            try? FileManager.default.removeItem(at: url)
        }
    }

    /// E-mail addresses never stand in a log or a report (spec C-13).
    nonisolated static func withoutAddresses(_ text: String) -> String {
        text.replacingOccurrences(of: #"[^\s@<>"'(]+@[\w-]+(\.[\w-]+)+"#, with: "<e-mail>", options: .regularExpression)
    }

    /// Waits until the lines handed over so far are on disk.
    static func flush() {
        queue.sync {}
    }
}
