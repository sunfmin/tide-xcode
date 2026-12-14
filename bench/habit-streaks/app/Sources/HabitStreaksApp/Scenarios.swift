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
            "detail", "A habit opened", state: AppState(path: [.detail("habit-walk")], habits: sample),
            fixtures: sampleFixtures,
            expect: [.screen("detail"), .shows(HabitID.grid), .shows(HabitID.toggle)]
        ),
        Scenario(
            "new-habit-filled", "The form filled in", state: AppState(habits: sample),
            fixtures: sampleFixtures,
            steps: [.send(.compose), .send(.editName(text: added)), .send(.pickSymbol("book.fill")),
                    .send(.pickColor(.coral)), .send(.setTarget(4))],
            expect: [.screen("new-habit"), .shows(HabitID.target)]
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
