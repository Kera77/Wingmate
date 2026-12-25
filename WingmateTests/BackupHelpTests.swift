import Foundation
import Testing
@testable import Wingmate

/// Settings export and import (spec BI), the stepped day sizes (spec K-22) and Wingmate Help (spec AI-21…AI-26).
@MainActor
struct BackupHelpTests {
    // MARK: - BI

    private let sample: [String: Any] = [
        "closeDelay": 1.5, "featureOrder": ["calendar", "notes"], "design": "glass",
        "moduleSizes": Data([1, 2, 3]), "home.tiles": ["a": ["b": true]],
        "notesDraftHTML": "<p>draft</p>", "calculatorText": "1+1", "claudeUsageAccounts": Data([9]),
        "mailAccounts": ["anna@example.com"], "weatherCity": Data([1]), "terminalCommands": Data([2]),
        "terminalTabs": ["/x"], "notesUnfinishedWrite": "text", "notificationSites": ["example.com": 1], "appleShortcuts.pinned": ["a"],
        "claudeUsageAlertState.1": Data([3]),
        "beeper-token": "x", "onboarding.completed": true, "NSWindow Frame": "1 2 3 4", "lastFeature": "ai"
    ]

    @Test func exportKeepsSettingsAndLeavesOutStateAndSecrets() throws {
        let data = try SettingsBackup.fileData(values: sample, includeNotes: false, appVersion: "1.0")
        let contents = try SettingsBackup.contents(of: data)
        #expect(Set(contents.values.keys) == ["closeDelay", "featureOrder", "design", "moduleSizes", "home.tiles"])
        #expect(contents.values["moduleSizes"] as? Data == Data([1, 2, 3]))
        #expect(contents.values["closeDelay"] as? Double == 1.5)
        #expect(!contents.includesNotes)
    }

    @Test func notesOnlyWithIncludeNotes() throws {
        let data = try SettingsBackup.fileData(values: sample, includeNotes: true, appVersion: "1.0")
        let contents = try SettingsBackup.contents(of: data)
        #expect(contents.values["notesDraftHTML"] as? String == "<p>draft</p>")
        #expect(contents.values["calculatorText"] == nil)
        // Personal lists come along only here; a half saved note never (spec BI-10).
        #expect(contents.values["notificationSites"] != nil && contents.values["appleShortcuts.pinned"] != nil)
        #expect(contents.values["notesUnfinishedWrite"] == nil)
    }

    @Test func importReplacesButKeepsTheDraftWithoutNotes() throws {
        let domain = "backup-test-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: domain))
        defer { defaults.removePersistentDomain(forName: domain) }
        defaults.set(3.0, forKey: "closeDelay")
        defaults.set("old", forKey: "roundedNotch")
        defaults.set("mine", forKey: "notesDraftHTML")
        defaults.set("ai", forKey: "lastFeature")
        let data = try SettingsBackup.fileData(values: ["closeDelay": 0.5], includeNotes: false, appVersion: "1.0")
        let contents = try SettingsBackup.contents(of: data)
        SettingsBackup.apply(contents, to: defaults, current: defaults.persistentDomain(forName: domain) ?? [:])
        #expect(defaults.double(forKey: "closeDelay") == 0.5)
        #expect(defaults.object(forKey: "roundedNotch") == nil)
        #expect(defaults.string(forKey: "notesDraftHTML") == "mine")
        #expect(defaults.string(forKey: "lastFeature") == "ai")
    }

    @Test func otherFilesAreRefused() {
        #expect(throws: SettingsBackup.Failure.self) { try SettingsBackup.contents(of: Data("{\"a\":1}".utf8)) }
        #expect(throws: SettingsBackup.Failure.self) { try SettingsBackup.contents(of: Data("nope".utf8)) }
        let newer = #"{"kind":"Wingmate Settings","format":99,"settings":{}}"#
        #expect(throws: SettingsBackup.Failure.self) { try SettingsBackup.contents(of: Data(newer.utf8)) }
    }

    // MARK: - K-22

    @Test func daySizesStepDownFromThePickedDay() {
        #expect(DayCell.dateSize(distance: 0) == 21)
        #expect(DayCell.dateSize(distance: 1) == 19)
        #expect(DayCell.dateSize(distance: -1) == 19)
        #expect(DayCell.dateSize(distance: 2) == 17)
        #expect(DayCell.dateSize(distance: 9) == 17)
        let day = Calendar.current.startOfDay(for: Date())
        let next = Calendar.current.date(byAdding: .day, value: 1, to: day) ?? day
        #expect(DayCell.distance(from: next, to: day) == 1)
    }

    // MARK: - AI-21…AI-26

    @Test func theGuideIsBundledWithoutItsMaintainerNote() {
        let guide = WingmateHelp.guide()
        #expect(guide.hasPrefix("## The notch"))
        #expect(guide.contains("Export Settings"))
        #expect(!guide.contains("spec AI-"))
    }

    /// Nothing in the guide tells how the app is built (spec AI-23).
    @Test func theGuideHasNothingTechnical() {
        let guide = WingmateHelp.guide()
        let words = [
            ".swift", "Swift", "SwiftUI", "AppKit", "UserDefaults", "EventKit", "AppleScript", "Keychain", "sqlite",
            "API", "SPEC", "Library/", "~/", ".json", ".log", "Process", "private framework", "CLI", "stream-json",
            "github", "source code"
        ]
        for word in words { #expect(!guide.contains(word), "\(word)") }
        #expect(guide.range(of: #"\b[A-Z]{1,3}-\d+\b"#, options: .regularExpression) == nil)
    }

    // MARK: - AI-29…AI-31

    @Test func theGuideSplitsIntoSections() {
        let sections = WingmateGuide.sections(of: WingmateHelp.guide())
        #expect(sections.first?.title == "The notch")
        #expect(sections.contains { $0.title == "Backup: export and import settings" })
        #expect(sections.allSatisfy { !$0.text.isEmpty && !$0.text.contains("## ") })
    }

    @Test func theGuideSearchRanksTitlesFirstAndIgnoresCaseAndAccents() {
        let sections = [
            GuideSection(id: 0, title: "Calendar", text: "Events and days."),
            GuideSection(id: 1, title: "Backup", text: "Export the settings, also the calendar colours."),
            GuideSection(id: 2, title: "Notes", text: "Write.")
        ]
        #expect(WingmateGuide.search("", in: sections) == sections)
        #expect(WingmateGuide.search("CALENDÁR?", in: sections).map(\.id) == [0, 1])
        #expect(WingmateGuide.search("hol van a backup", in: sections).map(\.id) == [1])
        #expect(WingmateGuide.search("xyz", in: sections).isEmpty)
    }

    @MainActor @Test func theGuideOpensWithAQuestionAndCloses() {
        let file = FileManager.default.temporaryDirectory.appendingPathComponent("guide-\(UUID().uuidString).json")
        let service = ClaudeChatService(file: file)
        service.startHelp()
        service.openGuide(query: "Where is the backup?")
        #expect(service.showsGuide && service.guideQuery == "Where is the backup?")
        service.newChat()
        #expect(!service.showsGuide)
    }

    @Test func everyModuleIsInTheGuide() {
        let guide = WingmateHelp.guide()
        for feature in FeatureID.allCases {
            #expect(guide.contains(feature.title), "\(feature.title)")
        }
    }

    /// The guide names every setting as the app shows it (spec AI-51): a new or renamed one fails here until
    /// `docs/HELP.md` has it.
    @Test func everySettingIsInTheGuide() throws {
        func plain(_ text: String) -> String {
            text.split(whereSeparator: \.isWhitespace).joined(separator: " ").lowercased()
        }
        let guide = plain(WingmateHelp.guide())
        // Not in user terms: the guide describes them in other words.
        let described: Set<String> = ["Beeper Desktop API", "Install Antigravity CLI…"]
        let sources = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Wingmate/Sources")
        let controls = "Toggle|Picker|DatePicker|LabeledContent|DisclosureGroup|SettingsSlider|SettingsRowLabel|ShortcutChoice"
        let everywhere = try NSRegularExpression(pattern: #"\b(?:"# + controls + #")\(\s*(?:title: )?"([^"\\]+)""#)
        let onPages = try NSRegularExpression(pattern: #"\b(?:Section|Button|sectionHeader)\(\s*"([^"\\]{4,})""#)
        let enumerator = try #require(FileManager.default.enumerator(at: sources, includingPropertiesForKeys: nil))
        var checked = 0
        for case let file as URL in enumerator where file.pathExtension == "swift" {
            let text = try String(contentsOf: file, encoding: .utf8)
            let isPage = file.path.contains("/Sources/Settings/")
            for pattern in isPage ? [everywhere, onPages] : [everywhere] {
                for match in pattern.matches(in: text, range: NSRange(text.startIndex..., in: text)) {
                    guard let range = Range(match.range(at: 1), in: text) else { continue }
                    let name = String(text[range])
                    checked += 1
                    let shown = plain(name.hasSuffix("…") ? String(name.dropLast()) : name)
                    #expect(described.contains(name) || guide.contains(shown), "\(file.lastPathComponent): \(name)")
                }
            }
        }
        #expect(checked > 150)
    }

    /// The names that come from lists, not from one control each (spec AI-51).
    @Test func everyListedChoiceIsInTheGuide() {
        let guide = WingmateHelp.guide().split(whereSeparator: \.isWhitespace).joined(separator: " ").lowercased()
        let names = SettingsTab.allCases.map(\.title) + SmartRule.allCases.map(\.title) + SnapAction.allCases.map(\.title)
            + AnnouncementKind.allCases.map(\.title) + QuickToggle.allCases.map(\.title) + CaptureMode.allCases.map(\.title)
            + EditorTool.allCases.map(\.title) + WingmateAlert.allCases.map(\.title) + NotchDesign.allCases.map(\.title)
            + TopRowControl.allCases.map(\.title) + Permission.allCases.map(\.title) + DeviceEvent.Category.allCases.map(\.title)
            + SwipeDial.Slot.allCases.map(\.title)
        for name in names { #expect(guide.contains(name.lowercased()), "\(name)") }
    }

    @Test func claudeGetsNoToolsAndNoUserSettings() {
        let arguments = WingmateHelp.claudeArguments(prompt: "How?", sessionID: nil, model: nil, guide: "G")
        let tools = arguments.firstIndex(of: "--tools").map { arguments[$0 + 1] }
        #expect(tools == "")
        #expect(arguments.contains("--strict-mcp-config"))
        #expect(arguments.contains("--disable-slash-commands"))
        #expect(arguments.firstIndex(of: "--setting-sources").map { arguments[$0 + 1] } == "")
        let prompt = arguments.firstIndex(of: "--system-prompt").map { arguments[$0 + 1] } ?? ""
        #expect(prompt.contains("Never talk about how Wingmate is built"))
        #expect(!arguments.contains("--append-system-prompt"))
    }

    @Test func codexGetsNoShellAndReadsNoUserConfig() {
        let arguments = WingmateHelp.codexArguments(prompt: "How?", threadID: nil, model: nil, thinksHarder: false, guide: "say \"hi\"\n")
        #expect(arguments.contains("features.shell_tool=false"))
        #expect(arguments.contains("features.unified_exec=false"))
        #expect(arguments.contains("--ignore-user-config"))
        #expect(arguments.last == "How?")
        #expect(arguments.contains { $0.hasPrefix("developer_instructions=\"") && $0.contains("say \\\"hi\\\"\\n") })
    }

    @Test func helpChatsAreMarkedAndOnlyTheNextChat() {
        let file = FileManager.default.temporaryDirectory.appendingPathComponent("help-\(UUID().uuidString).json")
        let service = ClaudeChatService(file: file)
        service.startHelp()
        #expect(service.isHelpShown)
        let id = service.begin("Where is the backup?")
        #expect(service.chats.first { $0.id == id }?.isHelp == true)
        #expect(service.chats.first { $0.id == id }?.listTitle.hasPrefix(WingmateHelp.symbol) == true)
        service.newChat()
        #expect(!service.isHelpShown)
        let plain = service.begin("Hi")
        #expect(service.chats.first { $0.id == plain }?.isHelp == nil)
    }
}
