import SwiftUI

/// The title of a part of a module's list; a click folds or unfolds the part (spec D-66).
struct FoldingHeader: View {
    let title: String
    @Binding var isFolded: Bool

    var body: some View {
        Button {
            withAnimation(Motion.quick) { isFolded.toggle() }
        } label: {
            HStack(spacing: 4) {
                Image(systemName: isFolded ? "chevron.right" : "chevron.down")
                    .font(.notch(size: 8, weight: .bold))
                    .frame(width: 10)
                Text(title).font(.notch(size: 10, weight: .semibold))
            }
            .foregroundStyle(Color.white.level(0.45))
            .frame(maxWidth: .infinity, minHeight: 16, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.notch)
        .help(isFolded ? "Show \(title)" : "Hide \(title)")
        .accessibilityAddTraits(.isHeader)
        .accessibilityValue(isFolded ? "Collapsed" : "Expanded")
    }
}
