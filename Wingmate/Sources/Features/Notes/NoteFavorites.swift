import Foundation
import Observation

/// The notes marked as favorites, kept only in Wingmate: Notes has no such mark for scripts (spec J-35).
@MainActor
@Observable
final class NoteFavorites {
    static let key = "notesFavorites"

    private var saved: [NoteSummary] {
        didSet { defaults.set(try? JSONEncoder().encode(saved), forKey: Self.key) }
    }
    /// Not in Notes now (deleted, or its account is off): hidden, not forgotten, so a restored note is back.
    private var missing: Set<String> = []
    @ObservationIgnored private let defaults: UserDefaults

    init(defaults: UserDefaults) {
        self.defaults = defaults
        saved = defaults.data(forKey: Self.key).flatMap { try? JSONDecoder().decode([NoteSummary].self, from: $0) } ?? []
    }

    /// In the order they were added.
    var notes: [NoteSummary] { saved.filter { !missing.contains($0.id) } }
    var ids: [String] { saved.map(\.id) }

    func contains(_ id: String) -> Bool { saved.contains { $0.id == id } }

    func toggle(_ note: NoteSummary) {
        missing.remove(note.id)
        if contains(note.id) { saved.removeAll { $0.id == note.id } } else { saved.append(note) }
    }

    /// Takes over the names and dates Notes has now.
    /// - Parameter found: the favorites among `asked` that are in Notes, outside its trash.
    func update(asked: [String], found: [NoteSummary]) {
        let found = Dictionary(found.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        let nowMissing = missing.subtracting(asked).union(asked.filter { found[$0] == nil })
        if nowMissing != missing { missing = nowMissing }
        let updated = saved.map { found[$0.id] ?? $0 }
        if updated != saved { saved = updated }
    }
}

extension NoteSummary {
    /// Its row under Favorites, told apart from its row in the folder's list (spec J-35).
    var favoriteRowID: String { "favorite." + id }
}

extension NotesStore {
    /// Renamed or deleted in Notes, also in a folder not listed now. A failed look-up changes nothing.
    /// - Parameter listed: the loaded list is fresh, so only the favorites outside it are asked for.
    func refreshFavorites(listed: Bool = false) async {
        let asked = favorites.ids
        guard !asked.isEmpty, access != .denied else { return }
        var found = listed ? notes.filter { asked.contains($0.id) } : []
        let rest = asked.filter { id in !found.contains { $0.id == id } }
        if !rest.isEmpty {
            guard let others = try? await bridge.summaries(of: rest) else { return }
            found += others
        }
        favorites.update(asked: asked, found: found)
    }
}
