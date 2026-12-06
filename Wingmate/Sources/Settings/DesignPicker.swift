import SwiftUI

/// The Design choice as equal segments that fill the row from edge to edge, however many
/// designs there are (spec D-34). Used in Settings › Appearance and in the tour.
struct DesignPicker: View {
    @Binding var selection: NotchDesign
    @Namespace private var marker

    var body: some View {
        HStack(spacing: 2) {
            ForEach(NotchDesign.allCases, id: \.self) { design in
                segment(design)
            }
        }
        .padding(2)
        .background(RoundedRectangle(cornerRadius: 7, style: .continuous).fill(Color.primary.opacity(0.07)))
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Design")
    }

    private func segment(_ design: NotchDesign) -> some View {
        let isOn = selection == design
        return Button {
            withAnimation(.snappy(duration: 0.2)) { selection = design }
        } label: {
            Text(design.title)
                .font(.system(size: 11, weight: isOn ? .semibold : .regular))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 4)
                .background {
                    if isOn {
                        RoundedRectangle(cornerRadius: 5, style: .continuous)
                            .fill(Color.primary.opacity(0.16))
                            .matchedGeometryEffect(id: "marker", in: marker)
                    }
                }
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}
