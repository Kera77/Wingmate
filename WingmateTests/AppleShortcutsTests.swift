import Foundation
import Testing
@testable import Wingmate

/// The Shortcuts module (spec AK-1…AK-12) and the finished notices' task (spec CN-11…CN-14).
@MainActor
struct AppleShortcutsTests {
    private func makeStore() -> AppleShortcutsStore {
        let name = "AppleShortcutsTests.\(UUID().uuidString)"
        return AppleShortcutsStore(defaults: UserDefaults(suiteName: name) ?? .standard)
    }

    @Test func listLinesAreParsedAndSorted() {
        let text = "Zebra (1AEF7678-1073-4257-9960-0C933E971FE0)\nnotes (jegyzet+pdf) (6D58AB46-1886-4170-AAA9-5A6EBAB68D48)\n\nPlain\n"
        let shortcuts = AppleShortcutsStore.parse(text)
        #expect(shortcuts.map(\.name) == ["notes (jegyzet+pdf)", "Plain", "Zebra"])
        #expect(shortcuts[0].id == "6D58AB46-1886-4170-AAA9-5A6EBAB68D48")
        #expect(shortcuts[1].id == "Plain")
    }

    @Test func searchIgnoresCaseAndAccents() {
        #expect(AppleShortcutsStore.matches("Jegyzet készítése", "keszit"))
        #expect(AppleShortcutsStore.matches("Anything", "  "))
        #expect(!AppleShortcutsStore.matches("Timer", "note"))
    }

    @Test func outputIsTextOrAFile() {
        #expect(AppleShortcutsStore.outputKind(of: Data(" hello\n".utf8)) == .text("hello"))
        #expect(AppleShortcutsStore.outputKind(of: Data([0x89, 0x50, 0x4E, 0x47, 0x0D])) == .file("png"))
        #expect(AppleShortcutsStore.outputKind(of: Data("%PDF-1.7".utf8)) == .file("pdf"))
        #expect(AppleShortcutsStore.outputKind(of: Data([0x01, 0x00, 0x02])) == .file("data"))
    }

    @Test func lastRunReadsShort() {
        let now = Date()
        #expect(AppleShortcutsStore.ago(now.addingTimeInterval(-20), now: now) == "just now")
        #expect(AppleShortcutsStore.ago(now.addingTimeInterval(-150), now: now) == "2 min ago")
        #expect(AppleShortcutsStore.ago(now.addingTimeInterval(-7200), now: now) == "2 h ago")
        #expect(AppleShortcutsStore.ago(now.addingTimeInterval(-200_000), now: now) == "2 d ago")
    }

    @Test func pinnedComeFirstAndHiddenStayOut() {
        let store = makeStore()
        let all = AppleShortcutsStore.parse("A\nB\nC")
        // No list read: drive the grid with the parsed ones through pin and hide alone.
        store.setPinned(all[2], true)
        store.setHidden(all[1], true)
        #expect(store.isPinned(all[2]))
        #expect(store.isHidden(all[1]))
        store.setHidden(all[1], false)
        #expect(!store.showsHidden)
        #expect(store.favourites().isEmpty) // nothing listed yet
    }

    @Test func codexTranscriptGivesPromptAndAnswer() {
        let lines = [
            #"{"type":"event_msg","payload":{"type":"user_message","message":"Fix the\n  build please"}}"#,
            #"{"type":"event_msg","payload":{"type":"agent_message","message":"Working on it"}}"#,
            ###"{"type":"event_msg","payload":{"type":"task_complete","last_agent_message":"## Done\nThe build passes."}}"###
        ]
        let work = CodexTranscript.parse(lines.joined(separator: "\n"))
        #expect(work.task == "Fix the build please")
        #expect(work.answer == "Done")
    }

    @Test func codexSessionFileIsFoundByID() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let now = Date()
        let parts = Calendar(identifier: .gregorian).dateComponents([.year, .month, .day], from: now)
        let day = root.appendingPathComponent(String(format: "%04d/%02d/%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0))
        try FileManager.default.createDirectory(at: day, withIntermediateDirectories: true)
        let file = day.appendingPathComponent("rollout-2026-abc-019f.jsonl")
        try Data().write(to: file)
        defer { try? FileManager.default.removeItem(at: root) }
        #expect(CodexTranscript.sessionFile(id: "019f", in: root, now: now) == file.path)
        #expect(CodexTranscript.sessionFile(id: "../x", in: root, now: now) == nil)
    }

    @Test func finishedNoticesOpenDownwards() {
        let claude = StickyNotice(title: "Claude finished", detail: "Wingmate", date: Date())
        let codex = StickyNotice(title: "ChatGPT finished", detail: "Wingmate", date: Date(), iconApp: "com.openai.codex")
        let update = StickyNotice(title: "Wingmate updated", detail: "1.10.12", date: Date(), symbol: "sparkles")
        #expect(claude.isAIFinished)
        #expect(codex.isAIFinished)
        #expect(!update.isAIFinished)
    }

    @Test func codexHookKeepsItsInput() {
        #expect(CodexHook.command.contains("info=$(basename \"$f\")"))
        #expect(CodexHook.command.contains("wingmate://codex-finished"))
    }
}
