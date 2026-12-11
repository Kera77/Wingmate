import SwiftUI

/// "New task" at the end of the selected list's tasks: Enter adds it to that list and leaves the
/// field ready for the next one (spec R-6b). Dates and "@List" are recognised as in quick add; the
/// calendar button picks a day and time right away (spec R-41).
struct NewTaskRow: View {
    var store: RemindersStore
    /// The list new tasks go to (spec R-15).
    var listID: String?
    /// The column it stands in (spec R-43).
    var side: RemindersStore.Side = .right

    @State private var text = ""
    @FocusState private var isFocused: Bool
    @Environment(\.takeKeyboard) private var takeKeyboard
    @Environment(\.unpinNotch) private var unpinNotch
    /// Had the cursor once, so losing it now sends the field back to the end (spec R-42).
    @State private var hadFocus = false
    /// The day and time chosen with the calendar button, nil until then (spec R-41).
    @State private var due: Date?
    @State private var hasTime = false
    @State private var showsDate = false
    /// The pickers' last height, to tell a part opening in them (spec R-47).
    @State private var pickerHeight: CGFloat = 0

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
                .id(Self.pickerID(side))
                // The notch grows once by the pickers; a part opening later is scrolled to (spec R-47).
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height in
                    defer { pickerHeight = height }
                    guard showsDate else { return }
                    if store.newTaskPickerHeight == 0 {
                        store.newTaskPickerSide = side
                        store.newTaskPickerHeight = height
                    } else if height > pickerHeight + 0.5 {
                        store.newTaskPickerGrew += 1
                    }
                }
                .onDisappear { if store.newTaskPickerSide == side { store.newTaskPickerHeight = 0 } }
            }
        }
        .padding(.vertical, 3)
        .padding(.leading, 6)
        .contentShape(Rectangle())
        .onTapGesture { isFocused = true }
        .task(id: store.focusesNewTask) { await focusIfAsked() }
        .onChange(of: isFocused) { _, focused in
            if focused { hadFocus = true } else if hadFocus, store.newTaskOnTop { store.newTaskOnTop = false }
        }
    }

    /// The chosen day (and time) once set, else a calendar mark.
    private var dateButton: some View {
        Button {
            if due == nil { due = Self.defaultDue() }
            if showsDate { store.newTaskPickerHeight = 0 }
            withAnimation(Motion.spring) { showsDate.toggle() }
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
        // Added from the drop-down's New task: the notch no longer stays pinned (spec R-44).
        if store.newTaskOnTop { unpinNotch() }
        text = ""
        due = nil
        hasTime = false
        if showsDate { store.newTaskPickerHeight = 0 }
        withAnimation(Motion.spring) { showsDate = false }
        isFocused = true
    }

    /// The first field to see the request takes it, once the module has opened (spec R-40).
    private func focusIfAsked() async {
        guard store.focusesNewTask else { return }
        DiagnosticsLog.append("focus", "new task field: asked (list \(listID ?? "none"), on top \(store.newTaskOnTop))")
        try? await Task.sleep(for: .milliseconds(350))
        // The view is built again while the notch opens: every live copy of the chosen column's field tries.
        guard store.focusesNewTask, store.newTaskSide == side, !Task.isCancelled else { return }
        // Asked again until the panel really has the keys: a click or a focus switch may take them back (spec R-43).
        var found = false
        for _ in 0..<8 where !Task.isCancelled {
            takeKeyboard()
            isFocused = true
            // SwiftUI's focus alone did not reach the field: the visible field takes it, as on a click.
            if let panel = NSApp.keyWindow as? NotchPanel, let field = field(in: panel) {
                found = true
                if !Self.isEditing(field, in: panel) { panel.makeFirstResponder(field) }
            }
            try? await Task.sleep(for: .milliseconds(150))
            if let panel = NSApp.keyWindow as? NotchPanel, let field = field(in: panel), Self.isEditing(field, in: panel) { break }
        }
        guard !Task.isCancelled else { return }
        let panel = NSApp.keyWindow as? NotchPanel
        let editing = panel.flatMap { field(in: $0) }.map { Self.isEditing($0, in: panel ?? NSWindow()) } ?? false
        let responder = NSApp.keyWindow?.firstResponder.map { String(describing: type(of: $0)) } ?? "none"
        DiagnosticsLog.append("focus", "new task field: found=\(found) editing=\(editing) focused=\(isFocused) "
            + "panel key=\(NSApp.keyWindow is NotchPanel) responder=\(responder) wingmate active=\(NSApp.isActive)")
        store.focusesNewTask = false
    }

    /// This column's New task field in the panel: of two, the left or the right one.
    private func field(in panel: NSWindow) -> NSTextField? {
        var fields: [NSTextField] = []
        Self.collectFields(in: panel.contentView, into: &fields)
        let sorted = fields.sorted { $0.convert($0.bounds, to: nil).minX < $1.convert($1.bounds, to: nil).minX }
        return side == .left ? sorted.first : sorted.last
    }

    /// The field takes the typing: its editor is the panel's first responder.
    private static func isEditing(_ field: NSTextField, in panel: NSWindow) -> Bool {
        field.currentEditor() != nil && panel.firstResponder === field.currentEditor()
    }

    /// The visible New task text fields in a view tree.
    private static func collectFields(in view: NSView?, into fields: inout [NSTextField]) {
        guard let view, !view.isHiddenOrHasHiddenAncestor else { return }
        if let field = view as? NSTextField, field.isEditable, !field.visibleRect.isEmpty,
           (field.placeholderString ?? field.placeholderAttributedString?.string) == "New task" {
            fields.append(field)
        }
        view.subviews.forEach { collectFields(in: $0, into: &fields) }
    }

    static func pickerID(_ side: RemindersStore.Side) -> String { "new-task-picker-\(side)" }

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
