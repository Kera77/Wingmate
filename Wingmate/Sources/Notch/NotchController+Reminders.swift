import SwiftUI

// MARK: - Reminders sizes (spec R-31, R-32, R-47)

extension NotchController {
    /// The "i" of a task opens its details: the notch grows around them, and back after Done or Cancel.
    func observeReminderEditing(_ reminders: RemindersStore) {
        model.isEditingReminder = reminders.editingID != nil
        model.reminderEditorContentHeight = reminders.editorContentHeight
        model.reminderPickerHeight = reminders.newTaskPickerHeight
        reminderEditObserver = observeChanges { [reminders] in
            _ = reminders.editingID
            _ = reminders.editorContentHeight
            _ = reminders.newTaskPickerHeight
        } onChange: { [weak self, reminders] in
            let editing = reminders.editingID != nil
            let height = reminders.editorContentHeight
            let picker = reminders.newTaskPickerHeight
            guard let self, self.model.isEditingReminder != editing || self.model.reminderEditorContentHeight != height
                || self.model.reminderPickerHeight != picker else { return }
            // The notch follows the fields as they grow (a date's calendar opens) (spec R-32), at
            // once: the system draws the glass darker for as long as its size animates (spec R-35).
            var atOnce = Transaction(animation: nil)
            atOnce.disablesAnimations = true
            withTransaction(atOnce) {
                self.model.isEditingReminder = editing
                self.model.reminderEditorContentHeight = height
            }
            // New task's pickers: the notch grows and shrinks with them, smoothly (spec R-47).
            if self.model.reminderPickerHeight != picker {
                withAnimation(Self.animation) { self.model.reminderPickerHeight = picker }
            }
        }
    }
}
