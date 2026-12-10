import SwiftUI

/// "New task" at the end of the selected list's tasks: Enter adds it to that list and leaves the
/// field ready for the next one (spec R-6b). Dates and "@List" are recognised as in quick add; the
/// calendar button picks a day and time right away (spec R-41).
struct NewTaskRow: View {
    var store: RemindersStore
    /// The list new tasks go to (spec R-15).
    var listID: String?

    @State private var text = ""
    @FocusState private var isFocused: Bool
    @Environment(\.takeKeyboard) private var takeKeyboard
    /// The day and time chosen with the calendar button, nil until then (spec R-41).
    @State private var due: Date?
    @State private var hasTime = false
    @State private var showsDate = false

    private var color: Color {
        (listID.flatMap { id in store.lists.first { $0.id == id } } ?? store.selectedList)?.color.color ?? RemindersView.blue
    }

    private var dueBinding: Binding<Date> {
        Binding(get: { due ?? Self.defaultDue() }, set: { due = $0 })
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                Image(systemName: "plus")
                    .font(.notch(size: 10, weight: .bold))
                    .foregroundStyle(color)
                    .frame(width: 17, height: 17)
                    .overlay(Circle().stroke(color.opacity(0.5), style: StrokeStyle(lineWidth: 1.2, dash: [2, 2])))
                TextField("New task", text: $text)
                    .textFieldStyle(.plain)
                    .font(.notch(size: 13, weight: .medium))
                    .focused($isFocused)
                    .onSubmit(add)
                if isFocused || !text.isEmpty || due != nil { dateButton }
            }
            if showsDate {
                VStack(alignment: .leading, spacing: 6) {
                    ReminderDayPicker(due: dueBinding)
                    ReminderChip(title: hasTime ? "No time" : "Time", symbol: "clock", isSelected: hasTime) {
                        withAnimation(Motion.quick) { hasTime.toggle() }
                    }
                    if hasTime { ReminderTimePicker(due: dueBinding) }
                }
                .padding(.leading, 25)
                .transition(.opacity)
            }
        }
        .padding(.vertical, 3)
        .padding(.leading, 6)
        .contentShape(Rectangle())
        .onTapGesture { isFocused = true }
        .task(id: store.focusesNewTask) { await focusIfAsked() }
    }

    /// The chosen day (and time) once set, else a calendar mark.
    private var dateButton: some View {
        Button {
            if due == nil { due = Self.defaultDue() }
            withAnimation(Motion.quick) { showsDate.toggle() }
        } label: {
            if let due {
                DuePill(text: due.formatted(hasTime
                    ? .dateTime.month(.abbreviated).day().hour().minute()
                    : .dateTime.month(.abbreviated).day()), urgency: nil)
            } else {
                Image(systemName: "calendar.badge.clock")
                    .font(.notch(size: 12))
                    .foregroundStyle(Color.white.level(0.6))
            }
        }
        .buttonStyle(.notch)
        .help("Pick a date and time")
    }

    private func add() {
        guard store.add(text, into: listID, due: due.map { ($0, hasTime) }) else { return }
        text = ""
        due = nil
        hasTime = false
        withAnimation(Motion.quick) { showsDate = false }
        isFocused = true
    }

    /// The first field to see the request takes it, once the module has opened (spec R-40).
    private func focusIfAsked() async {
        guard store.focusesNewTask else { return }
        try? await Task.sleep(for: .milliseconds(350))
        guard store.focusesNewTask, !Task.isCancelled else { return }
        store.focusesNewTask = false
        takeKeyboard()
        isFocused = true
    }

    /// Today, at the next whole hour.
    static func defaultDue(now: Date = Date()) -> Date {
        let calendar = Calendar.current
        let hour = calendar.component(.hour, from: now)
        return calendar.date(bySettingHour: min(hour + 1, 23), minute: 0, second: 0, of: now) ?? now
    }
}

/// The due date as a pill coloured by how near it is (spec R-9).
struct DuePill: View {
    let text: String
    let urgency: DueUrgency?
    var isDone = false

    /// Always white text on a filled bubble; the urgency stays in the fill (spec R-21).
    private var fill: Color {
        guard !isDone else { return .white.opacity(0.08) }
        switch urgency {
        case .overdue: return Theme.red.opacity(0.55)
        case .today: return Color.orange.opacity(0.55)
        case .tomorrow: return Theme.blue.opacity(0.55)
        case .later, nil: return .white.opacity(0.14)
        }
    }

    var body: some View {
        Text(text)
            .font(.notch(size: 10, weight: .semibold))
            .foregroundStyle(isDone ? Color.white.level(0.45) : .white)
            .padding(.horizontal, 6)
            .padding(.vertical, 1)
            .background(Capsule().fill(fill))
    }
}
