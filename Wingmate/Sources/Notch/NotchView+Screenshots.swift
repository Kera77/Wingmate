import SwiftUI

/// The screenshot tool under the closed notch (spec SH-1, SH-6): the modes while the shortcut is
/// held, then the shot that was just made.
extension NotchView {
    var showsScreenshotPeek: Bool {
        model.moduleChoice != nil || screenshots.choosing != nil || screenshots.audioPrompt != nil || screenshots.peek != nil
    }

    var screenshotPeekSize: CGSize {
        if let choice = model.moduleChoice {
            let count = CGFloat(max(choice.modules.count, 1))
            return CGSize(width: max(geometry.notchSize.width + 40, count * 84 + 24), height: geometry.notchSize.height + 74)
        }
        if screenshots.audioPrompt != nil { return geometry.recordingPromptSize }
        if screenshots.choosing != nil {
            let count = CGFloat(max(screenshots.settings.modes.count, 1))
            return CGSize(width: max(geometry.notchSize.width + 40, count * 84 + 24), height: geometry.notchSize.height + 74)
        }
        return geometry.screenshotPeekSize
    }

    @ViewBuilder var screenshotPeek: some View {
        if let choice = model.moduleChoice {
            NotchChooserBar(
                items: choice.modules.map { .init(id: $0.rawValue, symbol: $0.symbolName, title: $0.title) },
                chosen: choice.chosen.rawValue, notchHeight: geometry.notchSize.height
            )
        } else if screenshots.choosing != nil || screenshots.audioPrompt != nil {
            ScreenshotDropDown(screenshots: screenshots, notchHeight: geometry.notchSize.height)
        } else if let shot = screenshots.peek {
            ScreenshotPeekView(shot: shot, notchHeight: geometry.notchSize.height)
                // A click opens the editor, in the notch or in its window (spec SH-26).
                .contentShape(Rectangle())
                .onTapGesture { if !shot.isVideo { editScreenshot(shot.url) } }
        }
    }
}

/// The screenshot modes or a shortcut chain's modules side by side; the chosen one is lit
/// (spec SH-1, SC-5).
struct NotchChooserBar: View {
    struct Item: Identifiable {
        let id: String
        let symbol: String
        let title: String
    }

    let items: [Item]
    let chosen: String
    let notchHeight: CGFloat
    /// The chosen mode's icon and name float from here onto the sound bar (spec SH-36).
    var space: Namespace.ID?

    var body: some View {
        VStack(spacing: 0) {
            Color.clear.frame(height: notchHeight)
            HStack(spacing: 6) {
                ForEach(items) { item in
                    VStack(spacing: 5) {
                        Image(symbol: item.symbol).font(.notch(size: 18, weight: .medium))
                            .matched(item.id == chosen ? RecordingPromptView.iconID : nil, in: space)
                        Text(item.title).font(.notch(size: 10, weight: .semibold)).lineLimit(1).minimumScaleFactor(0.8)
                            .matched(item.id == chosen ? RecordingPromptView.titleID : nil, in: space)
                    }
                    .foregroundStyle(item.id == chosen ? Color.black : Color.white.level(0.75))
                    .frame(width: 78, height: 56)
                    .background(RoundedRectangle(cornerRadius: AppleStyle.corner(10), style: .continuous)
                        .fill(item.id == chosen ? Color.white : Theme.fill))
                }
            }
            .frame(maxHeight: .infinity)
        }
    }
}

/// The shot just made: its picture, "Copied · Saved", and the hint to open the editor (spec SH-6).
struct ScreenshotPeekView: View {
    let shot: ScreenshotShot
    let notchHeight: CGFloat

    var body: some View {
        VStack(spacing: 0) {
            Color.clear.frame(height: notchHeight)
            HStack(spacing: 12) {
                Group {
                    if let thumbnail = shot.thumbnail {
                        Image(nsImage: thumbnail).resizable().scaledToFill()
                    } else {
                        Color.white.level(0.1)
                    }
                }
                .frame(width: 64, height: 44)
                .clipShape(RoundedRectangle(cornerRadius: AppleStyle.corner(6), style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: AppleStyle.corner(6), style: .continuous).stroke(Color.white.level(0.2)))
                VStack(alignment: .leading, spacing: 2) {
                    Text(shot.isVideo ? "Recording saved" : "Screenshot")
                        .font(.notch(size: 13, weight: .semibold))
                        .foregroundStyle(.white)
                    Text(shot.isVideo ? "Copied · in Screenshots" : "Copied · Saved · click to edit")
                        .font(.notch(size: 11))
                        .foregroundStyle(Color.white.level(0.6))
                        .lineLimit(1)
                }
                Spacer(minLength: 0)
                Image(systemName: "checkmark.circle.fill").font(.notch(size: 18)).foregroundStyle(Theme.green)
            }
            .padding(.horizontal, 14)
            .frame(maxHeight: .infinity)
        }
    }
}
