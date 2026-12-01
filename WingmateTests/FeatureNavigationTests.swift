import Testing
@testable import Wingmate

struct FeatureNavigationTests {
    private let list: [FeatureID] = [.home, .calendar]

    @Test func stepsForwardAndBack() {
        #expect(FeatureID.neighbor(of: .home, in: list, direction: .next) == .calendar)
        #expect(FeatureID.neighbor(of: .calendar, in: list, direction: .previous) == .home)
    }

    @Test func doesNotWrapAround() {
        #expect(FeatureID.neighbor(of: .calendar, in: list, direction: .next) == nil)
        #expect(FeatureID.neighbor(of: .home, in: list, direction: .previous) == nil)
    }
}
