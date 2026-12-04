import SwiftUI

/// An incoming call in the notch's own row (spec P-1…P-3, P-8): who calls left of the notch,
/// the buttons to text, decline and answer right of it.
struct CallView: View {
    @Bindable var service: CallService
    let call: IncomingCall
    let notchSize: CGSize

    /// Room for the picture and the name on one side, the buttons on the other.
    static let sideWidth: CGFloat = 190
    static let composeHeight: CGFloat = 44
    private static var red: Color { Color.red }
    private static var green: Color { Theme.buttonGreen }

    @FocusState private var isFieldFocused: Bool

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 0) {
                HStack(spacing: 8) {
                    avatar
                    // Only the name (spec P-1): no line or number labels.
                    Text(service.contact?.name ?? call.caller)
                        .font(.notch(size: 13, weight: .semibold))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                }
                .padding(.leading, 12)
                .padding(.trailing, 6)
                .frame(width: Self.sideWidth, alignment: .leading)
                Color.clear.frame(width: notchSize.width)
                HStack(spacing: 10) {
                    roundButton("message.fill", color: service.isComposing ? ClaudeUsageView.blue : Color.white.level(0.22),
                                help: "Reply with a message") { service.toggleComposing() }
                    roundButton("phone.down.fill", color: Self.red, help: "Decline") { service.decline() }
                    roundButton("phone.fill", color: Self.green, help: "Answer") { service.accept() }
                }
                .padding(.trailing, 12)
                .frame(width: Self.sideWidth, alignment: .trailing)
            }
            .frame(height: notchSize.height)

            if service.isComposing { composer }
        }
    }

    /// The picture and the buttons fit the notch's row, also in a pill.
    private var circleSize: CGFloat { min(26, notchSize.height - 6) }

    private var avatar: some View {
        let initials = CallMatcher.initials(of: service.contact?.name ?? call.caller)
        return ZStack {
            Circle().fill(Color.white.level(0.18))
            if let data = service.contact?.imageData, let image = NSImage(data: data) {
                Image(nsImage: image)
                    .resizable()
                    .scaledToFill()
                    .clipShape(Circle())
            } else if initials.isEmpty {
                Image(systemName: "person.fill")
                    .font(.notch(size: 11))
                    .foregroundStyle(Color.white.level(0.8))
            } else {
                Text(initials)
                    .font(.notch(size: 10, weight: .semibold, design: .rounded))
                    .foregroundStyle(.white)
            }
        }
        .frame(width: circleSize, height: circleSize)
    }

    private func roundButton(_ symbol: String, color: Color, help: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.notch(size: 11, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: circleSize, height: circleSize)
                .background(Circle().fill(color))
                .contentShape(Circle())
        }
        .buttonStyle(.notch)
        .notchHover(.circle)
        .help(help)
    }

    /// Enter sends the text to the caller.
    private var composer: some View {
        HStack(spacing: 8) {
            TextField("Message to \(service.contact?.name ?? call.caller) — Enter sends", text: $service.draft)
                .textFieldStyle(.plain)
                .font(.notch(size: 12))
                .foregroundStyle(.white)
                .focused($isFieldFocused)
                .onSubmit { service.sendMessage() }
                .disabled(service.isSending)
            if service.isSending {
                ProgressView().controlSize(.small)
            }
        }
        .padding(.horizontal, 10)
        .frame(height: 28)
        .background(RoundedRectangle(cornerRadius: AppleStyle.corner(8), style: .continuous).fill(Color.white.level(0.12)))
        .padding(.horizontal, 14)
        .padding(.top, 3)
        .frame(height: Self.composeHeight, alignment: .top)
        .overlay(alignment: .bottomLeading) {
            if let error = service.sendError {
                Text(error)
                    .font(.notch(size: 10))
                    .foregroundStyle(Color.red)
                    .lineLimit(1)
                    .padding(.horizontal, 16)
                    .padding(.bottom, 1)
            }
        }
        .onAppear { isFieldFocused = true }
    }
}
