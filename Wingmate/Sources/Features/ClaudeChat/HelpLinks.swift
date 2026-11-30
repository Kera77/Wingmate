import SwiftUI

/// A place a Wingmate Help answer points to: a page of the settings or a module. Its button
/// under the answer opens it (spec AI-37).
enum HelpLink: Hashable {
    case settings(SettingsTab)
    case module(FeatureID)

    /// At most this many buttons under one answer.
    static let limit = 2

    var title: String {
        switch self {
        case .settings(let tab): "Open Settings › \(tab.title)"
        case .module(let feature): "Open \(feature.title)"
        }
    }

    var symbol: String {
        switch self {
        case .settings: "gearshape"
        case .module(let feature): feature.symbolName
        }
    }

    /// The places an answer names, in the order it names them: "Settings › Appearance › …"
    /// paths (the guide's own way of naming a setting) and "the Calendar module" (also
    /// "Calendar modul…" in other languages). The AI module itself is left out: the user is in it.
    static func links(in text: String) -> [HelpLink] {
        var found: [(position: Int, link: HelpLink)] = []
        let whole = NSRange(text.startIndex..., in: text)
        if let paths = try? NSRegularExpression(pattern: #"Settings\s*(?:›|>|»)\s*([A-Za-z][A-Za-z ]*)"#) {
            for match in paths.matches(in: text, range: whole) {
                guard let range = Range(match.range(at: 1), in: text), let tab = tab(startingWith: String(text[range])) else { continue }
                found.append((match.range.location, .settings(tab)))
            }
        }
        for feature in FeatureID.allCases where feature != .claudeChat {
            let name = NSRegularExpression.escapedPattern(for: feature.title)
            guard let regex = try? NSRegularExpression(pattern: #"\b"# + name + #"\s+modul"#, options: .caseInsensitive),
                  let match = regex.firstMatch(in: text, range: whole)
            else { continue }
            found.append((match.range.location, .module(feature)))
        }
        var links: [HelpLink] = []
        for entry in found.sorted(by: { $0.position < $1.position }) where !links.contains(entry.link) {
            links.append(entry.link)
        }
        return Array(links.prefix(limit))
    }

    /// The settings page whose name the words after "Settings ›" start with; the longest
    /// name wins ("Menu bar" over a page called "Menu").
    private static func tab(startingWith words: String) -> SettingsTab? {
        let words = words.lowercased()
        return SettingsTab.allCases
            .filter { tab in
                let title = tab.title.lowercased()
                guard words.hasPrefix(title) else { return false }
                let rest = words.dropFirst(title.count)
                return rest.first.map { !$0.isLetter } ?? true
            }
            .max { $0.title.count < $1.title.count }
    }
}

/// Where a Help answer's button sent the user, and the way back to the Help (spec AI-38):
/// a "Wingmate Help" chip shows there until it is clicked or the user goes elsewhere.
@MainActor
@Observable
final class HelpReturn {
    static let shared = HelpReturn()

    private(set) var link: HelpLink?
    /// The settings opened in their own window, not in the notch.
    private(set) var inWindow = false
    @ObservationIgnored private var back: (() -> Void)?
    /// Closes the settings window; set by the app.
    @ObservationIgnored var closeSettingsWindow: () -> Void = {}

    func went(to link: HelpLink, inWindow: Bool = false, back: @escaping () -> Void) {
        self.link = link
        self.inWindow = inWindow
        self.back = back
    }

    /// The chip's click: back to the Help conversation.
    func goBack() {
        let back = self.back
        let inWindow = self.inWindow
        clear()
        if inWindow { closeSettingsWindow() }
        back?()
    }

    /// Another module came: the way back is forgotten.
    func moved(to feature: FeatureID) {
        if case .module(let target) = link, target != feature { clear() }
    }

    /// The settings in the notch closed (back on the AI module anyway); or their window closed.
    func settingsClosed(window: Bool) {
        if case .settings = link, inWindow == window { clear() }
    }

    func clear() {
        link = nil
        inWindow = false
        back = nil
    }
}

private struct OpenHelpLinkKey: EnvironmentKey {
    static let defaultValue: (@MainActor (HelpLink) -> Void)? = nil
}

extension EnvironmentValues {
    /// Opens the place a Help answer names (spec AI-37); nil where it cannot (the menu bar chat).
    var openHelpLink: (@MainActor (HelpLink) -> Void)? {
        get { self[OpenHelpLinkKey.self] }
        set { self[OpenHelpLinkKey.self] = newValue }
    }
}

/// The buttons under a Help answer (spec AI-37).
struct HelpLinkButtons: View {
    let links: [HelpLink]
    @Environment(\.openHelpLink) private var open

    var body: some View {
        if let open, !links.isEmpty {
            HStack(spacing: 6) {
                ForEach(links, id: \.self) { link in
                    Button { open(link) } label: {
                        Label(link.title, systemImage: link.symbol)
                            .font(.notch(size: 11, weight: .semibold))
                            .lineLimit(1)
                            .padding(.horizontal, 9)
                            .frame(height: 22)
                            .background(Capsule().fill(Theme.blue.opacity(0.85)))
                            .contentShape(Capsule())
                    }
                    .buttonStyle(.notch)
                    .notchHover(.capsule)
                    .foregroundStyle(.white)
                    .help("Open it; a Wingmate Help button there brings you back")
                }
            }
            .padding(.vertical, 2)
        }
    }
}

/// "‹ Wingmate Help" where a Help answer sent the user: back to the conversation (spec AI-38).
struct HelpBackChip: View {
    var body: some View {
        Button { HelpReturn.shared.goBack() } label: {
            Label(WingmateHelp.title, systemImage: "chevron.left")
                .font(.system(size: 11, weight: .medium))
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(Capsule().fill(Theme.blue.opacity(0.85)))
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .foregroundStyle(.white)
        .help("Back to Wingmate Help")
        .accessibilityLabel("Back to Wingmate Help")
    }
}
