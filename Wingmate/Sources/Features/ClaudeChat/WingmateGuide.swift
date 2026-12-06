import SwiftUI

/// The user guide read and searched in the app, without any AI: nothing leaves the Mac (spec AI-29…AI-31).
struct GuideSection: Identifiable, Equatable, Sendable {
    let id: Int
    let title: String
    let text: String
}

enum WingmateGuide {
    /// Every `##` and `###` heading of the guide with the text under it.
    static func sections(of body: String) -> [GuideSection] {
        var sections: [GuideSection] = []
        var title: String?
        var lines: [String] = []
        func close() {
            guard let title else { return }
            let text = lines.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
            if !text.isEmpty { sections.append(GuideSection(id: sections.count, title: title, text: text)) }
        }
        for line in body.components(separatedBy: "\n") {
            if line.hasPrefix("## ") || line.hasPrefix("### ") {
                close()
                title = line.drop { $0 == "#" }.trimmingCharacters(in: .whitespaces)
                lines = []
            } else {
                lines.append(line)
            }
        }
        close()
        return sections
    }

    /// The sections with the most words of the query (any language, case and accents ignored);
    /// an empty query keeps them all in order (spec AI-30).
    static func search(_ query: String, in sections: [GuideSection]) -> [GuideSection] {
        let words = Set(normalized(query).split { !$0.isLetter && !$0.isNumber }.map(String.init).filter { $0.count >= 3 })
        guard !words.isEmpty else { return sections }
        let scored = sections.compactMap { section -> (GuideSection, Int)? in
            let title = normalized(section.title)
            let text = normalized(section.text)
            let score = words.reduce(0) { sum, word in
                sum + (title.contains(word) ? 3 : 0) + (text.contains(word) ? 1 : 0)
            }
            return score > 0 ? (section, score) : nil
        }
        return scored.sorted { $0.1 != $1.1 ? $0.1 > $1.1 : $0.0.id < $1.0.id }.map(\.0)
    }

    private static func normalized(_ text: String) -> String {
        text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
    }

    /// Is there an AI on the Mac to ask (spec AI-29)?
    static var hasAnyAI: Bool { ClaudeCLI.locate() != nil || CodexCLI.locate() != nil || GeminiCLI.locate() != nil }
}

extension ClaudeChatService {
    /// The guide, searched for `query` (spec AI-30).
    func openGuide(query: String = "") {
        guideQuery = query
        showsGuide = true
    }
}

/// The guide in place of the help chat: a search field and the matching sections (spec AI-30).
struct WingmateGuideView: View {
    @Bindable var service: ClaudeChatService
    @State private var sections: [GuideSection] = []
    @FocusState private var isTyping: Bool

    var body: some View {
        let found = WingmateGuide.search(service.guideQuery, in: sections)
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .font(.notch(size: 12))
                    .foregroundStyle(Color.white.level(0.5))
                TextField("Search the guide", text: $service.guideQuery)
                    .textFieldStyle(.plain)
                    .font(.notch(size: 13))
                    .focused($isTyping)
                Button {
                    withAnimation(Motion.quick) { service.showsGuide = false }
                } label: {
                    Image(systemName: "xmark")
                        .font(.notch(size: 11, weight: .semibold))
                        .foregroundStyle(Color.white.level(0.6))
                        .frame(width: 22, height: 22)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.notch)
                .help("Close the guide")
                .accessibilityLabel("Close the guide")
            }
            .padding(.horizontal, 10)
            .frame(height: 30)
            .background(RoundedRectangle(cornerRadius: AppleStyle.corner(9), style: .continuous).fill(Color.white.level(0.1)))
            Text("The Wingmate user guide, on this Mac. Nothing is sent anywhere.")
                .font(.notch(size: 10))
                .foregroundStyle(Color.white.level(0.45))
            ScrollView(.vertical) {
                LazyVStack(alignment: .leading, spacing: 12) {
                    if found.isEmpty {
                        Text("Nothing in the guide matches. Try an English word, such as Settings or Calendar.")
                            .font(.notch(size: 12))
                            .foregroundStyle(Color.white.level(0.6))
                    }
                    ForEach(found) { section in
                        VStack(alignment: .leading, spacing: 4) {
                            Text(section.title)
                                .font(.notch(size: 13, weight: .semibold))
                                .foregroundStyle(.white)
                            Text(section.text)
                                .font(.notch(size: 12))
                                .foregroundStyle(Color.white.level(0.8))
                                .textSelection(.enabled)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.vertical, 2)
            }
            .scrollIndicators(.never)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .onAppear {
            sections = WingmateGuide.sections(of: WingmateHelp.guide())
            DispatchQueue.main.async { isTyping = true }
        }
    }
}

/// Opens the guide from the help chat: always offered, nothing is sent (spec AI-30).
struct GuideButton: View {
    var service: ClaudeChatService
    var title = "Browse the guide"
    var query = ""

    var body: some View {
        Button {
            service.openGuide(query: query)
        } label: {
            Label(title, systemImage: "book")
                .font(.notch(size: 12, weight: .medium))
                .padding(.horizontal, 10)
                .frame(height: 24)
                .background(Capsule(style: .continuous).fill(Color.white.level(0.12)))
                .contentShape(Capsule())
        }
        .buttonStyle(.notch)
        .notchHover(.capsule)
        .foregroundStyle(Color.white.level(0.85))
    }
}
