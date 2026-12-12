import SwiftUI

/// The Notes folder of each calendar's meeting notes, on the Calendar page (spec J-23).
struct MeetingNotesSection: View {
    var calendar: CalendarService
    @Bindable private var meetings = MeetingNotes.shared
    @State private var isOpen = false
    @State private var folders: [NotesFolder] = []
    @State private var error: String?

    var body: some View {
        Section {
            DisclosureGroup("Meeting notes", isExpanded: $isOpen) {
                if let error {
                    Text(error).foregroundStyle(.secondary)
                } else if folders.isEmpty {
                    ProgressView().controlSize(.small)
                } else {
                    ForEach(calendar.calendars, id: \.calendarIdentifier) { calendar in
                        folderPicker(BookingCalendarPicker.name(calendar), id: calendar.calendarIdentifier)
                    }
                }
            }
            // Only when opened: the first look at Notes asks for its permission (spec J-2).
            .task(id: isOpen) {
                guard isOpen, folders.isEmpty else { return }
                error = nil
                do {
                    folders = try await NotesBridge().folders().filter { !$0.isAll }
                } catch {
                    self.error = "Notes is not available. \(error)"
                }
            }
        } footer: {
            Text("The Notes folder each calendar's meeting notes go to. Opening Notes in the notch during a meeting "
                + "starts a note named after it; nothing is saved until you write something.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    private func folderPicker(_ title: String, id: String) -> some View {
        Picker(title, selection: Binding(
            // A folder deleted in Notes counts as the default one.
            get: { folders.first { $0.id == meetings.folders[id] }?.id },
            set: { meetings.folders[id] = $0 }
        )) {
            Text("Default folder").tag(String?.none)
            ForEach(folders) { folder in
                Text("\(folder.name) (\(folder.account))").tag(Optional(folder.id))
            }
        }
    }
}
