import AppKit

// MARK: - Typing goes on where it stood (spec F-22)

/// The text field or editor that had the caret, and its selection.
struct TypingPlace {
    weak var view: NSView?
    let selection: NSRange
    let feature: FeatureID
    let opening: Int
}

extension NotchController {
    /// The hand-over is dropped only when the panel asked for the keys after it began.
    nonisolated static func reclaimsKeys(wantedBefore: Bool, wantsNow: Bool) -> Bool { wantsNow && !wantedBefore }

    func rememberTypingPlace() {
        guard model.isExpanded, model.wantsKeyboard, let view = panel.firstResponder as? NSView else { return }
        // A text field types through the window's shared editor: the field itself is kept.
        let text = view as? NSTextView
        let owner = text?.isFieldEditor == true ? text?.delegate as? NSView : view
        typingPlace = TypingPlace(
            view: owner, selection: text?.selectedRange() ?? NSRange(), feature: model.currentFeature, opening: openings
        )
    }

    func returnToTypingPlace() {
        defer { typingPlace = nil }
        guard let place = typingPlace, place.feature == model.currentFeature, place.opening == openings,
              let view = place.view, view.window === panel, !(panel.firstResponder is NSText),
              panel.makeFirstResponder(view)
        else { return }
        // A field selects all its text when it gets the caret: the next key would replace it.
        (view as? NSTextField)?.currentEditor()?.selectedRange = place.selection
    }

    /// Activating apps and taking the panel off the screen would jolt the closing (spec D-76).
    func giveKeyboardBackAfterClosing() {
        panel.makeFirstResponder(nil) // Nothing typed meanwhile lands in the closed module.
        guard !keyboardBackPending else { return }
        keyboardBackPending = true
        DispatchQueue.main.asyncAfter(deadline: .now() + closingUntil.timeIntervalSinceNow) { [weak self] in
            MainActor.assumeIsolated {
                guard let self else { return }
                self.keyboardBackPending = false
                guard !self.model.isExpanded || !self.model.wantsKeyboard else { return }
                self.giveKeyboardBack(evenIfNotKey: true)
            }
        }
    }
}
