import SwiftUI

/// The calculator notepad: type calculations on the left, results appear on the right.
struct CalculatorEditor: NSViewRepresentable {
    @Binding var text: String
    /// Shown and ready for typing: the caret goes to a new line (spec SZ-10).
    var isActive = true
    /// The selection as it changes (spec SZ-27, SZ-32).
    var onSelection: ((NSRange) -> Void)?
    @Environment(\.notchDesign) private var design

    func makeCoordinator() -> Coordinator {
        Coordinator(text: $text)
    }

    func makeNSView(context: Context) -> NSScrollView {
        let scrollView = CalculatorTextView.makeScrollView(text: text)
        (scrollView.documentView as? CalculatorTextView)?.delegate = context.coordinator
        // The day's exchange rates, when a newer publication is due (spec SZ-39).
        CurrencyRateService.shared.refreshIfStale()
        return scrollView
    }

    func updateNSView(_ scrollView: NSScrollView, context: Context) {
        context.coordinator.text = $text
        context.coordinator.onSelection = onSelection
        // Lighter colours on glass (spec SZ-34).
        (scrollView.documentView as? CalculatorTextView)?.resultsView.onGlass = design != .black
        if isActive, !context.coordinator.wasActive, let textView = scrollView.documentView as? CalculatorTextView {
            // After this update, once the view is in its window.
            DispatchQueue.main.async { textView.focusForTyping() }
        }
        context.coordinator.wasActive = isActive
        // New rates: the currency results again (spec SZ-39).
        let rates = CurrencyRateService.shared.rates
        if context.coordinator.rates != rates, let textView = scrollView.documentView as? CalculatorTextView {
            context.coordinator.rates = rates
            textView.refreshResults()
        }
        // Another editor (other display, menu bar panel) changed the shared text.
        guard let textView = scrollView.documentView as? CalculatorTextView, textView.string != text else { return }
        textView.string = text
    }

    @MainActor
    final class Coordinator: NSObject, NSTextViewDelegate {
        var text: Binding<String>
        var wasActive = false
        var rates: CurrencyRates?
        var onSelection: ((NSRange) -> Void)?

        init(text: Binding<String>) {
            self.text = text
        }

        func textDidChange(_ notification: Notification) {
            guard let textView = notification.object as? NSTextView else { return }
            text.wrappedValue = textView.string
        }

        func textViewDidChangeSelection(_ notification: Notification) {
            guard let onSelection, let textView = notification.object as? NSTextView else { return }
            let range = textView.selectedRange()
            DispatchQueue.main.async { onSelection(range) }
        }
    }
}

/// Lock icon: gray when off, green when the panel is kept open (spec SZ-8).
struct PinButton: View {
    let isPinned: Bool
    let action: () -> Void

    /// Blue while pinned, like the keyboard lock (spec SZ-8).
    static let activeColor = ClaudeUsageView.blue

    var body: some View {
        Button(action: action) {
            Image(systemName: isPinned ? "lock.fill" : "lock.open.fill")
                .font(.notch(size: 12, weight: .semibold))
                .frame(width: TrailingControlsMetrics.buttonWidth, height: 22)
                .foregroundStyle(isPinned ? Self.activeColor : Color.white.level(0.45))
                .contentShape(Rectangle())
        }
        .buttonStyle(.notch)
        .notchHover(.capsule)
        .help(isPinned ? "Pinned: stays open" : "Pin: keep open")
    }
}

/// Calculator feature in the notch.
struct CalculatorFeatureView: View {
    @Bindable var store: CalculatorStore
    var isActive = false

    var body: some View {
        VStack(spacing: 2) {
            CalculatorEditor(text: $store.text, isActive: isActive) { store.selection = $0 }
            // The selection sum or the grand total (spec SZ-27, SZ-30).
            if let status = store.status {
                Text(status)
                    .font(.notch(size: 11, weight: .medium))
                    .monospacedDigit()
                    .foregroundStyle(Color(nsColor: CalculatorResultsView.sumColor(onGlass: true)))
                    .lineLimit(1)
                    .frame(maxWidth: .infinity, alignment: .trailing)
                    .padding(.trailing, 8)
                    .padding(.bottom, 2)
                    .textSelection(.enabled)
            }
        }
        .padding(.top, 4)
    }
}
