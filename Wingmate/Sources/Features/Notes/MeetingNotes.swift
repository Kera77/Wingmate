import Foundation
import Observation

/// Where the meetings' notes go and which note belongs to which meeting (spec J-21, J-23).
@MainActor
@Observable
final class MeetingNotes {
    static let shared = MeetingNotes()

    private static let foldersKey = "meetingNoteFolders"
    private static let notesKey = "meetingNotes"
    @ObservationIgnored private let defaults: UserDefaults

    /// The Notes folder of each calendar, by the calendar's identifier; none: Notes' default folder.
    var folders: [String: String] {
        didSet { defaults.set(folders, forKey: Self.foldersKey) }
    }
    /// The saved note of each meeting, by the event's id.
    /// shortcut: never pruned (about 100 bytes a meeting), drop old ones if it grows to thousands.
    @ObservationIgnored var notes: [String: String] {
        didSet { defaults.set(notes, forKey: Self.notesKey) }
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        folders = defaults.dictionary(forKey: Self.foldersKey) as? [String: String] ?? [:]
        notes = defaults.dictionary(forKey: Self.notesKey) as? [String: String] ?? [:]
    }

    /// The meetings in progress, the one that started last first (spec J-21, J-22).
    nonisolated static func ongoing(in events: [CalendarEvent], now: Date) -> [CalendarEvent] {
        events.filter { !$0.isAllDay && $0.isOngoing(at: now) }.sorted { $0.start > $1.start }
    }

    /// Where the text under the title line starts; 0 when the first line is empty.
    nonisolated static func bodyStart(in text: String) -> Int {
        let string = text as NSString
        let first = string.paragraphRange(for: NSRange(location: 0, length: 0))
        let isBlank = string.substring(with: first).trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        return isBlank ? 0 : first.length
    }

    /// Anything written under the title (spec J-21).
    nonisolated static func hasBody(_ text: String) -> Bool {
        let body = (text as NSString).substring(from: bodyStart(in: text))
        return !body.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    /// The text without its title line, which stands on the left (spec J-19).
    static func body(of note: NSAttributedString) -> NSAttributedString {
        let start = bodyStart(in: note.string)
        return note.attributedSubstring(from: NSRange(location: start, length: note.length - start))
    }

    /// The note with a new text under its title line.
    static func replacingBody(of note: NSAttributedString, with body: NSAttributedString) -> NSAttributedString {
        let start = bodyStart(in: note.string)
        let result = NSMutableAttributedString(attributedString: note.attributedSubstring(from: NSRange(location: 0, length: start)))
        // A note of only a title has no line break yet.
        if start > 0, !result.string.hasSuffix("\n") { result.append(RichNoteFormat.plain("\n")) }
        result.append(body)
        return result
    }
}
