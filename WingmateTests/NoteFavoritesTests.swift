import Foundation
import Testing
@testable import Wingmate

@MainActor
struct NoteFavoritesTests {
    private func makeDefaults() -> UserDefaults {
        UserDefaults(suiteName: "WingmateTests-\(UUID().uuidString)") ?? .standard
    }

    private let first = NoteSummary(id: "a", name: "A", modified: 1)
    private let second = NoteSummary(id: "b", name: "B", modified: 2)

    @Test func favoritesAreKeptAndTakenAway() {
        let defaults = makeDefaults()
        let favorites = NoteFavorites(defaults: defaults)
        favorites.toggle(first)
        favorites.toggle(second)
        #expect(NoteFavorites(defaults: defaults).notes == [first, second])
        favorites.toggle(first)
        #expect(NoteFavorites(defaults: defaults).notes == [second])
    }

    /// Renamed in Notes: the new name; deleted: hidden until it is restored (spec J-35).
    @Test func favoritesFollowNotes() {
        let defaults = makeDefaults()
        let favorites = NoteFavorites(defaults: defaults)
        favorites.toggle(first)
        favorites.toggle(second)
        let renamed = NoteSummary(id: "a", name: "A2", modified: 3)
        favorites.update(asked: ["a", "b"], found: [renamed])
        #expect(favorites.notes == [renamed])
        #expect(favorites.contains("b"))
        // Added while Notes was asked: not taken for deleted.
        let third = NoteSummary(id: "c", name: "C", modified: 4)
        favorites.toggle(third)
        favorites.update(asked: ["a", "b"], found: [renamed, second])
        #expect(favorites.notes == [renamed, second, third])
    }

    /// Spec J-35: a lazy list leaves one of two rows with the same identity empty.
    @Test func aFavoritesTwoRowsAreToldApart() {
        #expect(first.favoriteRowID != first.id && first.favoriteRowID != second.favoriteRowID)
    }

    @Test func favoritesStayOutOfTheBackup() {
        #expect(SettingsBackup.excludedKeys.contains(NoteFavorites.key))
    }
}
