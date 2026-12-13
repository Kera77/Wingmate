import SwiftUI

extension IndicatorLayout {
    /// The eye and the reading (spec WA-4).
    static func watchWidth(_ glance: ScreenWatchService.Glance) -> CGFloat {
        let font = NSFont.systemFont(ofSize: 11, weight: .semibold)
        let text = ceil((glance.text as NSString).size(withAttributes: [.font: font]).width)
        return 1 + 16 + (glance.text.isEmpty ? 0 : 4 + text) + 1
    }
}

extension ScreenWatchService {
    /// What stands beside the notch: the newest watch's reading and how many run.
    struct Glance: Equatable {
        let text: String
        let count: Int
    }

    var glance: Glance? {
        guard let last = watches.last else { return nil }
        let reading = last.shortReading
        return Glance(text: watches.count > 1 ? "\(reading) +\(watches.count - 1)" : reading, count: watches.count)
    }
}

/// The eye beside the closed notch (spec WA-4).
struct WatchSlot: View {
    let glance: ScreenWatchService.Glance

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: "eye")
                .font(.notch(size: 11, weight: .semibold))
                .foregroundStyle(Theme.blue)
                .frame(width: 16)
            if !glance.text.isEmpty {
                Text(glance.text)
                    .font(.notch(size: 11, weight: .semibold))
                    .monospacedDigit()
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .fixedSize()
            }
        }
        // A point on either side, like a ring's (spec N-61).
        .padding(.horizontal, 1)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Watching an area of the screen")
    }
}

/// Under the row on hover: each watch's picture, rule, since when, and Stop (spec WA-4).
struct WatchLabel: View {
    var service = ScreenWatchService.shared

    var body: some View {
        VStack(spacing: 2) {
            ForEach(service.watches) { watch in
                HStack(spacing: 8) {
                    if let thumbnail = watch.thumbnail {
                        Image(nsImage: thumbnail).resizable().scaledToFit().frame(width: 40, height: 22)
                            .clipShape(RoundedRectangle(cornerRadius: 3))
                    }
                    VStack(alignment: .leading, spacing: 0) {
                        Text(watch.rule.title).font(.notch(size: 11, weight: .semibold)).foregroundStyle(.white).lineLimit(1)
                        Text("Watching since \(watch.since.formatted(date: .omitted, time: .shortened))")
                            .font(.notch(size: 10)).foregroundStyle(Color.white.level(0.6)).lineLimit(1)
                    }
                    Spacer(minLength: 4)
                    Button("Stop") { service.stop(watch.id) }
                        .buttonStyle(.notch)
                        .font(.notch(size: 11, weight: .semibold))
                        .foregroundStyle(.white)
                }
                .padding(.horizontal, 12)
                .frame(height: IndicatorLayout.labelHeight - 4)
            }
        }
    }
}
