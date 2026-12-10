import Foundation
import Testing
@testable import Wingmate

/// The Google Chat app's newest release from GitHub's answer (spec GW-46).
struct GoogleChatAppDownloadTests {
    @Test func readsTheZipAndChecksums() throws {
        let json = """
        {"tag_name": "v1.1", "assets": [
          {"name": "SHA256SUMS.txt", "browser_download_url": "https://example.com/SHA256SUMS.txt"},
          {"name": "Google-Chat-1.1.zip", "browser_download_url": "https://example.com/Google-Chat-1.1.zip"}]}
        """
        let release = try #require(GoogleChatAppDownload.release(fromJSON: Data(json.utf8)))
        #expect(release.version == "1.1")
        #expect(release.archive.lastPathComponent == "Google-Chat-1.1.zip")
        #expect(GoogleChatAppDownload.release(fromJSON: Data(#"{"tag_name": "v1", "assets": []}"#.utf8)) == nil)
    }
}
