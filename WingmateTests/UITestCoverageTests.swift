import Foundation
import Testing
@testable import Wingmate

/// Every module and settings tab has its UI test (spec U-26): the UI tests list them by name.
struct UITestCoverageTests {
    private func source(_ file: String) throws -> String {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        return try String(contentsOf: root.appending(path: "WingmateUITests/" + file), encoding: .utf8)
    }

    @Test func everyModuleIsInTheUITests() throws {
        let text = try source("NotchUITests.swift")
        for feature in FeatureID.allCases {
            #expect(text.contains("\"\(feature.rawValue)\""), "NotchUITests.modules misses \(feature.rawValue)")
        }
    }

    @Test func everySettingsTabIsInTheUITests() throws {
        let text = try source("SettingsUITests.swift")
        for tab in SettingsTab.allCases {
            #expect(text.contains("\"\(tab.rawValue)\""), "SettingsUITests.tabs misses \(tab.rawValue)")
        }
    }
}
