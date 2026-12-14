import SwiftUI
import TideScene

extension PlantCare {
    /// Reading the plants answers the sample.
    static let loadsSample = AppFixtures(loads: [.plants(sample)])
    /// Reading fails once, then answers the sample.
    static let failsOnce = AppFixtures(loads: [.failure(failure), .plants(sample)])

    /// The scenarios: every state a screen shows, and the flows between
    /// them. Previews, tests, the native host and store screenshots all
    /// read these, and nothing else.
    public static let scenarios: [Scenario<PlantCare>] = [
        Scenario(
            "list-loaded", "Five plants", state: AppState(list: .loaded(sample), today: today),
            fixtures: loadsSample,
            expect: [.screen("list"), .items(role: "row", ids: sample.map(\.id))]
        ),
        Scenario(
            "recovered", "Fails, then recovers on retry", state: AppState(list: .loading, today: today),
            fixtures: failsOnce,
            steps: [.send(.refresh), .advance(300), .send(.refresh), .advance(300)],
            expect: [.items(role: "row", ids: sample.map(\.id)), .hides(PlantID.failure)]
        ),
        Scenario(
            "add-sheet", "Adding a plant",
            state: AppState(list: .loaded(sample), today: today, adding: PlantDraft(name: "Olive tree", room: "Balcony", interval: 10)),
            fixtures: loadsSample,
            expect: [.screen("add"), .shows(PlantID.nameField), .shows(PlantID.confirmAdd)]
        ),
        Scenario(
            "add-plant", "Adds a plant", state: AppState(list: .loaded(sample), today: today),
            fixtures: loadsSample,
            steps: [.send(.startAdding), .send(.editDraft(added)), .send(.add)],
            expect: [.screen("list"), .items(role: "row", ids: sample.map(\.id) + ["plant-1"])]
        ),
        Scenario(
            "water-plant", "Opens an overdue plant, waters it, goes back", state: AppState(list: .loaded(sample), today: today),
            fixtures: loadsSample,
            steps: [.send(.open(id: "plant-monstera")), .send(.water(id: "plant-monstera")), .send(.back)],
            expect: [.screen("list"), .shows("plant-monstera")]
        ),
        Scenario(
            "detail", "An overdue plant opened",
            state: AppState(path: [.detail("plant-monstera")], list: .loaded(sample), today: today),
            fixtures: loadsSample,
            expect: [.screen("detail"), .shows(PlantID.water), .shows(PlantID.intervalStepper)]
        ),
    ]

    /// The view a scenario shows after its steps: what a preview draws.
    @MainActor
    public static func preview(_ id: String) -> some View {
        let scenario = scenarios.first { $0.id == id }!
        return view(scenario.shown) { _ in }
    }
}

#Preview("Five plants") { PlantCare.preview("list-loaded") }
#Preview("Empty") { PlantCare.preview("list-empty") }
#Preview("Long name") { PlantCare.preview("list-long") }
#Preview("Many plants") { PlantCare.preview("list-many") }
#Preview("Failure") { PlantCare.preview("list-failure") }
#Preview("Add") { PlantCare.preview("add-sheet") }
#Preview("Detail") { PlantCare.preview("detail") }
