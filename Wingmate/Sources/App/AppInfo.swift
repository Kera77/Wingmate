import Foundation

enum AppInfo {
    static var version: String {
        string(for: "CFBundleShortVersionString", in: .main) ?? "0.0.0"
    }

    static var build: String {
        string(for: "CFBundleVersion", in: .main) ?? "0"
    }

    static var bundleIdentifier: String {
        Bundle.main.bundleIdentifier ?? "com.peterkereki.Wingmate"
    }

    /// The local Dev build (scripts/dev.sh, spec U-13): never updates itself.
    static var isDevBuild: Bool {
        (bundleIdentifier.hasSuffix(".debug") || bundleIdentifier.hasSuffix(".uitest")) && !isRunningTests
    }

    /// The UI test build started by WingmateUITests (`-uiTesting`, spec U-25, U-27): its own empty
    /// settings, fixed test data, nothing from outside.
    static let isUITesting = bundleIdentifier.hasSuffix(".uitest") && ProcessInfo.processInfo.arguments.contains("-uiTesting")

    /// The Dev build runs in its own window, not in the notch, unless started with
    /// `-WingmateDevNotch YES` (`scripts/dev.sh notch`, spec U-15).
    static let isDevWindow = isDevBuild && !UserDefaults.standard.bool(forKey: "WingmateDevNotch")

    static var isRunningTests: Bool {
        ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil
    }

    static let repositoryURL = URL(string: "https://github.com/Kera77/Wingmate")

    static func string(for key: String, in bundle: Bundle) -> String? {
        bundle.object(forInfoDictionaryKey: key) as? String
    }
}
