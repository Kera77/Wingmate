import AppKit
import SwiftUI

/// Where the colours stand in Center (spec MB-17, MB-18): the bar shows the gradient, three
/// knobs in their own colours mark up to where the start colour stays solid, the middle colour's
/// place and from where the end colour stays solid. Small marks under it at the thirds and the
/// half pull the knobs onto them. A drag moves the knob nearest to where it started.
struct MiddleStopSlider: View {
    @Binding var style: MenuBarTintStyle
    @Environment(\.colorScheme) private var colorScheme
    @State private var dragging: MenuBarTintStyle.Stop?

    private let knob: CGFloat = 16

    var body: some View {
        GeometryReader { proxy in
            let track = max(proxy.size.width - knob, 1)
            let colors = style.colors(dark: colorScheme == .dark)
            ZStack(alignment: .topLeading) {
                LinearGradient(stops: style.stops(dark: colorScheme == .dark), startPoint: .leading, endPoint: .trailing)
                    .frame(height: 8)
                    .clipShape(Capsule())
                    .overlay(Capsule().strokeBorder(.secondary.opacity(0.4), lineWidth: 0.5))
                    .padding(.horizontal, knob / 2)
                    .offset(y: (knob - 8) / 2)
                ForEach(MenuBarTintStyle.middleMarks, id: \.self) { mark in
                    Capsule()
                        .fill(.secondary)
                        .frame(width: 1.5, height: 4)
                        .offset(x: knob / 2 + track * mark - 0.75, y: knob + 2)
                }
                ForEach(Array(MenuBarTintStyle.Stop.allCases.enumerated()), id: \.offset) { index, stop in
                    Circle()
                        .fill(TintColor.color(colors.indices.contains(index) ? colors[index] : "#FFFFFF"))
                        .overlay(Circle().strokeBorder(.white, lineWidth: 2))
                        .shadow(color: .black.opacity(0.3), radius: 1.5, y: 0.5)
                        .frame(width: knob, height: knob)
                        .scaleEffect(dragging == stop ? 1.15 : 1)
                        .offset(x: track * style.location(of: stop))
                        .zIndex(dragging == stop ? 1 : 0)
                }
            }
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 0)
                .onChanged { drag in
                    let raw = Double((drag.location.x - knob / 2) / track)
                    let stop = dragging ?? nearest(to: Double((drag.startLocation.x - knob / 2) / track))
                    dragging = stop
                    move(stop, to: raw)
                }
                .onEnded { _ in dragging = nil })
        }
        .frame(height: knob + 6)
        .animation(.snappy(duration: 0.15), value: dragging)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Color stops")
        .accessibilityValue(Self.percents(style))
    }

    /// The knob nearest a place on the bar; of two equally near, the middle one.
    private func nearest(to value: Double) -> MenuBarTintStyle.Stop {
        MenuBarTintStyle.Stop.allCases.min { first, second in
            let one = abs(style.location(of: first) - value), two = abs(style.location(of: second) - value)
            return one == two ? first == .middle : one < two
        } ?? .middle
    }

    private func move(_ stop: MenuBarTintStyle.Stop, to value: Double) {
        var moved = style
        moved.move(stop, to: value)
        let before = style.location(of: stop), after = moved.location(of: stop)
        guard after != before else { return }
        if MenuBarTintStyle.middleMarks.contains(after) {
            NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now)
        }
        style = moved
    }

    /// "0 · 50 · 100 %".
    static func percents(_ style: MenuBarTintStyle) -> String {
        MenuBarTintStyle.Stop.allCases.map { String(Int((style.location(of: $0) * 100).rounded())) }
            .joined(separator: " · ") + " %"
    }
}
