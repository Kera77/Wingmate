import Testing
@testable import Wingmate

@MainActor
struct AgentFilesTests {
    @Test func aFileTwoSessionsChangedIsMarkedForBoth() {
        let pending: [String: Set<String>] = [
            "a": ["/repo/Notch/NotchView.swift", "/repo/CHANGELOG.md"],
            "b": ["/repo/CHANGELOG.md"],
            "c": []
        ]
        let entries = AgentFiles.entries(pending, relativeTo: ["a": "/repo", "b": "/repo", "c": "/repo"])
        #expect(entries["a"]?.files == ["CHANGELOG.md", "Notch/NotchView.swift"])
        #expect(entries["a"]?.shared == ["CHANGELOG.md"])
        #expect(entries["b"]?.shared == ["CHANGELOG.md"])
        // Nothing pending: no line.
        #expect(entries["c"] == nil)
    }
}
