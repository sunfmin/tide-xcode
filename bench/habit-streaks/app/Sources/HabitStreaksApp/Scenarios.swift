import SwiftUI
import TideScene

extension HabitStreaks {
    static let sampleFixtures = AppFixtures(habits: sample)

    /// The scenarios: every state a screen shows, and the flows between
    /// them. Previews, tests, the native host and store screenshots all
    /// read these, and nothing else.
    public static let scenarios: [Scenario<HabitStreaks>] = [
        Scenario(
            "list", "Five habits", state: AppState(habits: sample),
            fixtures: sampleFixtures,
            expect: [.screen("list"), .items(role: "row", ids: sample.map(\.id))]
        ),
        Scenario(
            "list-empty", "No habits yet", state: AppState(habits: []),
            fixtures: AppFixtures(habits: []),
            expect: [.shows(HabitID.empty), .items(role: "row", ids: [])]
        ),
        Scenario(
            "list-long", "A name too long for one line", state: AppState(habits: [longName] + sample),
            fixtures: sampleFixtures,
            expect: [.items(role: "row", ids: [longName.id] + sample.map(\.id))]
        ),
        Scenario(
            "list-many", "More habits than the screen holds", state: AppState(habits: many),
            fixtures: sampleFixtures,
            expect: [.items(role: "row", ids: many.map(\.id))]
        ),
        Scenario(
            "detail", "A habit opened", state: AppState(path: [.detail("habit-walk")], habits: sample),
            fixtures: sampleFixtures,
            expect: [.screen("detail"), .shows(HabitID.grid), .shows(HabitID.toggle)]
        ),
        Scenario(
            "detail-sparse", "A habit kept a few days a week", state: AppState(path: [.detail("habit-journal")], habits: sample),
            fixtures: sampleFixtures,
            expect: [.screen("detail"), .shows(HabitID.current)]
        ),
        Scenario(
            "new-habit", "The new-habit form, blank", state: AppState(habits: sample),
            fixtures: sampleFixtures,
            steps: [.send(.compose)],
            expect: [.screen("new-habit"), .shows(HabitID.nameField), .shows(HabitID.save)]
        ),
        Scenario(
            "new-habit-filled", "The form filled in", state: AppState(habits: sample),
            fixtures: sampleFixtures,
            steps: [.send(.compose), .send(.editName(text: added)), .send(.pickSymbol("book.fill")),
                    .send(.pickColor(.coral)), .send(.setTarget(4))],
            expect: [.screen("new-habit"), .shows(HabitID.target)]
        ),
        Scenario(
            "new-habit-missing", "Add pressed with no name", state: AppState(habits: sample),
            fixtures: sampleFixtures,
            steps: [.send(.compose), .send(.save)],
            expect: [.screen("new-habit"), .shows(HabitID.missing)]
        ),
        Scenario(
            "add-habit", "Adds a habit", state: AppState(habits: sample),
            fixtures: sampleFixtures,
            steps: [.send(.compose), .send(.editName(text: added)), .send(.save)],
            expect: [.screen("list"), .items(role: "row", ids: sample.map(\.id) + ["habit-1"])]
        ),
        Scenario(
            "check-today", "Checks off a habit for today", state: AppState(habits: sample),
            fixtures: sampleFixtures,
            steps: [.send(.toggleToday(id: "habit-read"))],
            expect: [.screen("list"), .shows("habit-read")]
        ),
    ]

    /// The view a scenario shows after its steps: what a preview draws.
    @MainActor
    public static func preview(_ id: String) -> some View {
        let scenario = scenarios.first { $0.id == id }!
        return view(scenario.shown) { _ in }
    }
}

#Preview("Habits") { HabitStreaks.preview("list") }
#Preview("Empty") { HabitStreaks.preview("list-empty") }
#Preview("Detail") { HabitStreaks.preview("detail") }
#Preview("New habit") { HabitStreaks.preview("new-habit-filled") }
