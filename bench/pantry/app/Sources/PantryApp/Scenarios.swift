import SwiftUI
import TideScene

extension Pantry {
    /// The service answers the sample.
    static let loadsSample = AppFixtures(loads: [.items(sample)])
    /// The service fails once, then answers the sample.
    static let failsOnce = AppFixtures(loads: [.failure(failure), .items(sample)])

    static func ids(_ items: [Item]) -> [String] { AppState(list: .loaded(items)).shownItems.map(\.id) }

    /// The scenarios: every state a screen shows, and the flows between them.
    public static let scenarios: [Scenario<Pantry>] = [
        Scenario(
            "list-loaded", "The pantry, grouped by location", state: AppState(list: .loaded(sample)),
            fixtures: loadsSample,
            expect: [.screen("list"), .items(role: "row", ids: ids(sample))]
        ),
        Scenario(
            "list-denied", "The user denied access", state: AppState(list: .denied),
            fixtures: AppFixtures(loads: [.items(sample)], grantsAccess: false),
            steps: [.send(.requestAccess), .advance(300)],
            expect: [.shows(PantryID.denied), .shows(PantryID.requestAccess)]
        ),
        Scenario(
            "recovered", "Fails, then recovers on retry", state: AppState(list: .loading),
            fixtures: failsOnce,
            steps: [.send(.refresh), .advance(300), .send(.refresh), .advance(300)],
            expect: [.items(role: "row", ids: ids(sample)), .hides(PantryID.failure)]
        ),
        Scenario(
            "add-blank", "Add pressed with no name", state: AppState(list: .loaded(sample)),
            fixtures: loadsSample,
            steps: [.send(.startAdd), .send(.saveNew)],
            expect: [.screen("add"), .shows(PantryID.missing)]
        ),
        Scenario(
            "add-item", "Adds an item and opens it", state: AppState(list: .loaded(sample)),
            fixtures: loadsSample,
            steps: [
                .send(.startAdd), .send(.editName(added.name)), .send(.editQuantity(added.quantity)),
                .send(.editExpiry(added.expires)), .send(.saveNew),
            ],
            expect: [.screen("detail"), .shows("item-1")]
        ),
        Scenario(
            "used-up", "Opens an item and marks it used up", state: AppState(list: .loaded(sample)),
            fixtures: loadsSample,
            steps: [.send(.open(id: "item-yogurt")), .send(.usedUp(id: "item-yogurt"))],
            expect: [.screen("list"), .hides("item-yogurt"), .shows(PantryID.undo)]
        ),
    ]

    /// The view a scenario shows after its steps: what a preview draws.
    @MainActor
    public static func preview(_ id: String) -> some View {
        let scenario = scenarios.first { $0.id == id }!
        return view(scenario.shown) { _ in }
    }
}

#Preview("Pantry") { Pantry.preview("list-loaded") }
#Preview("Empty") { Pantry.preview("list-empty") }
#Preview("Detail") { Pantry.preview("detail") }
#Preview("Add") { Pantry.preview("add-form") }
