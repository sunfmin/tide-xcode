import SwiftUI
import TideScene

extension TideStarter {
    static let sample = [
        Item("item-first", "Plan the first screen"),
        Item("item-second", "Review it on the host", done: true),
        Item("item-third", "Ask the owner to approve the core flow"),
    ]

    /// The service answers the sample.
    static let loadsSample = AppFixtures(loads: [.items(sample)])
    /// The service fails once, then answers the sample.
    static let failsOnce = AppFixtures(loads: [.failure("The server did not answer."), .items(sample)])

    /// The scenarios: every state a screen shows, and the flows between
    /// them. Previews, tests, the native host and store screenshots all
    /// read these, and nothing else.
    public static let scenarios: [Scenario<TideStarter>] = [
        Scenario(
            "list-loaded", "Three items", state: AppState(list: .loaded(sample)),
            fixtures: loadsSample,
            expect: [.screen("list"), .items(role: "row", ids: sample.map(\.id))]
        ),
        Scenario(
            "list-empty", "No items yet", state: AppState(list: .loaded([])),
            fixtures: AppFixtures(loads: [.items([])]),
            expect: [.shows(StarterID.empty), .items(role: "row", ids: [])]
        ),
        Scenario(
            "list-loading", "Loading", state: AppState(list: .loading),
            fixtures: loadsSample,
            expect: [.shows(StarterID.loading), .hides(StarterID.add)]
        ),
        Scenario(
            "list-failure", "The service failed", state: AppState(list: .failed("The server did not answer.")),
            fixtures: loadsSample,
            expect: [.shows(StarterID.failure), .shows(StarterID.retry)]
        ),
        Scenario(
            "list-denied", "The user denied access", state: AppState(list: .denied),
            fixtures: AppFixtures(loads: [.items(sample)], grantsAccess: false),
            steps: [.send(.requestAccess), .advance(300)],
            expect: [.shows(StarterID.denied), .shows(StarterID.requestAccess)]
        ),
        Scenario(
            "recovered", "Fails, then recovers on retry", state: AppState(list: .loading),
            fixtures: failsOnce,
            steps: [.send(.refresh), .advance(300), .send(.refresh), .advance(300)],
            expect: [.items(role: "row", ids: sample.map(\.id)), .hides(StarterID.failure)]
        ),
        Scenario(
            "add-item", "Adds an item", state: AppState(list: .loaded(sample)),
            fixtures: loadsSample,
            steps: [.send(.edit(text: "Write the release notes")), .send(.add)],
            expect: [.items(role: "row", ids: sample.map(\.id) + ["item-1"])]
        ),
        Scenario(
            "edit-item", "Opens an item, renames it, goes back", state: AppState(list: .loaded(sample)),
            fixtures: loadsSample,
            steps: [
                .send(.open(id: "item-first")), .send(.editTitle(text: "Plan the first two screens")),
                .send(.rename), .send(.back),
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
            "detail", "An item opened",
            state: AppState(path: [.detail("item-first")], list: .loaded(sample), titleDraft: sample[0].title),
            fixtures: loadsSample,
            expect: [.screen("detail"), .shows(StarterID.titleField), .shows(StarterID.toggle)]
        ),
    ]

    /// The view a scenario shows after its steps: what a preview draws.
    @MainActor
    public static func preview(_ id: String) -> some View {
        let scenario = scenarios.first { $0.id == id }!
        return view(scenario.shown) { _ in }
    }
}

#Preview("Three items") { TideStarter.preview("list-loaded") }
#Preview("Empty") { TideStarter.preview("list-empty") }
#Preview("Failure") { TideStarter.preview("list-failure") }
#Preview("Denied") { TideStarter.preview("list-denied") }
#Preview("Detail") { TideStarter.preview("detail") }
