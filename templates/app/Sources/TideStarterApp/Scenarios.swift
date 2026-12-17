import SwiftUI
import TideScene

extension TideStarter {
    /// The service answers the sample.
    static var loadsSample: AppFixtures { AppFixtures(loads: [.items(sample)]) }
    /// The service fails once, then answers the sample.
    static var failsOnce: AppFixtures { AppFixtures(loads: [.failure(failure), .items(sample)]) }

    /// The scenarios: every state a screen shows, and the flows between
    /// them. Previews, tests, the native host and store screenshots all
    /// read these, and nothing else. Built anew each time it is read, in
    /// the locale the host draws them in: the sample is that locale's.
    public static var scenarios: [Scenario<TideStarter>] { [
        Scenario(
            "list-loaded", "What a person has after some months of use", state: AppState(list: .loaded(sample)),
            fixtures: loadsSample,
            expect: [.screen("list"), .items(role: "row", ids: sample.map(\.id))]
        ),
        Scenario(
            "list-empty", "No items yet", state: AppState(list: .loaded([])),
            fixtures: AppFixtures(loads: [.items([])]),
            expect: [.shows(StarterID.empty), .items(role: "row", ids: [])]
        ),
        Scenario(
            "list-long", "A title too long for one line", state: AppState(list: .loaded([longTitle] + sample)),
            fixtures: loadsSample,
            expect: [.items(role: "row", ids: [longTitle.id] + sample.map(\.id))]
        ),
        Scenario(
            "list-many", "More items than the screen holds", state: AppState(list: .loaded(many)),
            fixtures: loadsSample,
            expect: [.items(role: "row", ids: many.map(\.id))]
        ),
        Scenario(
            "list-loading", "Loading", state: AppState(list: .loading),
            fixtures: loadsSample,
            expect: [.shows(StarterID.loading), .shows(StarterID.add)]
        ),
        Scenario(
            "list-failure", "The service failed", state: AppState(list: .failed(failure)),
            fixtures: loadsSample,
            expect: [.shows(StarterID.failure), .shows(StarterID.retry), .shows(StarterID.add)]
        ),
        Scenario(
            "list-denied", "The user refused access", state: AppState(list: .denied),
            fixtures: AppFixtures(loads: [.denied]),
            steps: [.send(.openSettings)],
            expect: [.shows(StarterID.denied), .shows(StarterID.openSettings), .shows(StarterID.add)]
        ),
        Scenario(
            "recovered", "Fails, then recovers on retry", state: AppState(list: .loading),
            fixtures: failsOnce,
            steps: [.send(.refresh), .advance(300), .send(.refresh), .advance(300)],
            expect: [.items(role: "row", ids: sample.map(\.id)), .hides(StarterID.failure)]
        ),
        Scenario(
            "new-item", "An item just added, its title still to be typed", state: AppState(list: .loaded(sample)),
            fixtures: loadsSample,
            steps: [.send(.add)],
            expect: [.screen("detail"), .shows(StarterID.titleField), .shows(StarterID.toggle)]
        ),
        Scenario(
            "add-item", "Adds an item, names it, goes back", state: AppState(list: .loaded(sample)),
            fixtures: loadsSample,
            steps: [.send(.add), .send(.editTitle(text: added)), .send(.back)],
            expect: [.screen("list"), .items(role: "row", ids: sample.map(\.id) + ["item-1"])]
        ),
        Scenario(
            "edit-item", "Opens an item, renames it, goes back", state: AppState(list: .loaded(sample)),
            fixtures: loadsSample,
            steps: [
                .send(.open(id: "item-first")), .send(.editTitle(text: renamed)), .send(.back),
            ],
            expect: [.screen("list"), .items(role: "row", ids: sample.map(\.id))]
        ),
        Scenario(
            "complete-item", "Opens an item, completes it, goes back", state: AppState(list: .loaded(sample)),
            fixtures: loadsSample,
            steps: [.send(.open(id: "item-third")), .send(.toggle(id: "item-third")), .send(.back)],
            expect: [.screen("list"), .shows("item-third")]
        ),
        Scenario(
            "delete-item", "Deletes an item from a list longer than the screen, which offers to undo it", state: AppState(list: .loaded(many)),
            fixtures: loadsSample,
            steps: [.send(.delete(id: "item-second"))],
            expect: [.screen("list"), .items(role: "row", ids: many.map(\.id).filter { $0 != "item-second" }), .shows(StarterID.undo)]
        ),
        Scenario(
            "detail", "An item opened",
            state: AppState(path: [.detail("item-first")], list: .loaded(sample)),
            fixtures: loadsSample,
            expect: [.screen("detail"), .shows(StarterID.titleField), .shows(StarterID.toggle), .shows(StarterID.delete)]
        ),
    ] }

    /// The view a scenario shows after its steps: what a preview draws.
    @MainActor
    public static func preview(_ id: String) -> some View {
        let scenario = scenarios.first { $0.id == id }!
        return view(scenario.shown) { _ in }
    }
}

#Preview("Loaded") { TideStarter.preview("list-loaded") }
#Preview("Empty") { TideStarter.preview("list-empty") }
#Preview("Long title") { TideStarter.preview("list-long") }
#Preview("Many items") { TideStarter.preview("list-many") }
#Preview("Failure") { TideStarter.preview("list-failure") }
#Preview("Denied") { TideStarter.preview("list-denied") }
#Preview("Item deleted") { TideStarter.preview("delete-item") }
#Preview("Detail") { TideStarter.preview("detail") }
#Preview("New item") { TideStarter.preview("new-item") }
