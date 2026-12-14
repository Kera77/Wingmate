import SwiftUI

extension NotchIndicatorView {
    /// Claude's request with its buttons (spec CQ-10), or the swiped-down finished task (CN-10).
    @ViewBuilder func noticeDropDown(_ notice: StickyNotice) -> some View {
        if let request = notice.request {
            NoticeRequestRows(text: request, choices: notice.reply?.choices ?? [], answer: answerNotice)
                .frame(height: NoticeRequestRows.height(of: notice), alignment: .top)
                .transition(.dropReveal)
        } else if notice.hasDetails {
            NoticeTaskRows(sessionName: notice.sessionName, answer: notice.answer)
                .frame(height: NoticeTaskRows.height(of: notice), alignment: .top)
                .transition(.dropReveal)
        }
    }
}

/// Under Claude's question or permission request: the whole request, and the buttons under it on
/// the right, so they always fit (spec CQ-10).
struct NoticeRequestRows: View {
    let text: String
    let choices: [String]
    let answer: (String) -> Void

    static let maxLines = 4

    static func height(of notice: StickyNotice) -> CGFloat {
        let text = notice.request ?? ""
        let lines = min(maxLines, text.split(separator: "\n").reduce(0) {
            $0 + max(1, ($1.count + NoticeTaskRows.lineCharacters - 1) / NoticeTaskRows.lineCharacters)
        })
        return 8 + CGFloat(lines) * 15 + (notice.reply?.choices.isEmpty == false ? 28 : 0)
    }

    var body: some View {
        VStack(alignment: .trailing, spacing: 6) {
            Text(text)
                .font(.notch(size: 11))
                .foregroundStyle(Color.white.level(0.85))
                .lineLimit(Self.maxLines)
                .truncationMode(.tail)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
            if !choices.isEmpty {
                HStack(spacing: 6) {
                    ForEach(choices, id: \.self) { choice in
                        NoticeChoiceButton(title: choice, isFirst: choice == choices.first) { answer(choice) }
                    }
                }
            }
        }
        .padding(.horizontal, 12)
        .padding(.top, 2)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
