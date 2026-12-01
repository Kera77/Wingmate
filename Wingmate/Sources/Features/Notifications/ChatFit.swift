import SwiftUI

/// An opened conversation sets the notch's height: the sender's name at the top, the whole thread,
/// the reply field just fitting at the bottom; a sent reply grows it by its own height (spec E-39).
@MainActor
@Observable
final class ChatFit {
    static let shared = ChatFit()

    /// The open conversation's card, and its full height.
    private(set) var openID: String?
    private(set) var cardHeight: CGFloat = 0
    /// Where the list holding it starts, from the panel's top.
    private(set) var listTop: CGFloat = 0
    /// Room under the card: the list's padding and the panel's bottom edge.
    static let bottomRoom: CGFloat = 16

    /// The panel height that shows the whole card; nil without an open conversation.
    var neededHeight: CGFloat? {
        guard openID != nil, cardHeight > 0 else { return nil }
        return listTop + cardHeight + Self.bottomRoom
    }

    func report(_ id: String, height: CGFloat) {
        guard openID != id || abs(cardHeight - height) > 0.5 else { return }
        withAnimation(Motion.spring) {
            openID = id
            cardHeight = height
        }
    }

    func close(_ id: String) {
        guard openID == id else { return }
        withAnimation(Motion.spring) {
            openID = nil
            cardHeight = 0
        }
    }

    func setListTop(_ top: CGFloat) {
        if abs(listTop - top) > 0.5 { listTop = top }
    }
}

extension View {
    /// A chat card that opened by a click or a badge: its height sets the notch's (spec E-39).
    func fitsChat(id: String, isOpen: Bool) -> some View {
        onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height in
            if isOpen { ChatFit.shared.report(id, height: height) }
        }
        .onChange(of: isOpen) { _, open in if !open { ChatFit.shared.close(id) } }
        .onDisappear { ChatFit.shared.close(id) }
    }

    /// The scrolling list of chat cards: where it starts in the panel (spec E-39).
    func chatFitList() -> some View {
        onGeometryChange(for: CGFloat.self) { $0.frame(in: .global).minY } action: { ChatFit.shared.setListTop($0) }
    }
}
