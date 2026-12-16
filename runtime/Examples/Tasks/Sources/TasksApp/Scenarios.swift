import SwiftUI
import TideScene

extension Tasks {
    static let sample = [
        TaskItem("task-groceries", "Buy groceries"),
        TaskItem("task-dentist", "Call the dentist", done: true),
        TaskItem("task-report", "Send the quarterly report"),
    ]

    /// The service answers the sample.
    static let loadsSample = TasksFixtures(loads: [.items(sample)])
    /// The service fails once, then answers the sample.
    static let failsOnce = TasksFixtures(loads: [.failure("The server did not answer."), .items(sample)])

    static let many = (1...40).map { TaskItem(String(format: "task-%02d", $0), "Task number \($0)") }

    /// The scenarios: every state a screen shows, and the flows between them.
    public static let scenarios: [Scenario<Tasks>] = [
        Scenario(
            "list-loaded", "Three tasks", state: TasksState(list: .loaded(sample)),
            fixtures: loadsSample,
            expect: [.screen("list"), .items(role: "row", ids: sample.map(\.id))]
        ),
        Scenario(
            "list-long", "Forty tasks, scrolled", state: TasksState(list: .loaded(many)),
            fixtures: TasksFixtures(loads: [.items(many)]),
            expect: [.items(role: "row", ids: many.map(\.id))]
        ),
        Scenario(
            "list-end", "Forty tasks, scrolled to the last", state: TasksState(list: .loaded(many)),
            fixtures: TasksFixtures(loads: [.items(many)]),
            expect: [.items(role: "row", ids: many.map(\.id))], scroll: "task-40"
        ),
        Scenario(
            "list-sidebar", "Three tasks beside the sidebar", state: TasksState(list: .loaded(sample), sidebar: true),
            fixtures: loadsSample,
            expect: [.screen("list"), .items(role: "row", ids: sample.map(\.id))]
        ),
        Scenario(
            "list-selection", "Three tasks, the selected one opened beside them",
            state: TasksState(list: .loaded(sample), sidebar: true, selects: true),
            fixtures: loadsSample,
            expect: [.screen("list"), .items(role: "row", ids: sample.map(\.id))]
        ),
        Scenario(
            "list-empty", "No tasks yet", state: TasksState(list: .loaded([])),
            fixtures: TasksFixtures(loads: [.items([])]),
            expect: [.shows(TasksID.empty), .items(role: "row", ids: [])]
        ),
        Scenario(
            "list-loading", "Loading", state: TasksState(list: .loading),
            fixtures: loadsSample,
            expect: [.shows(TasksID.loading), .hides(TasksID.add)]
        ),
        Scenario(
            "list-failure", "The service failed", state: TasksState(list: .failed("The server did not answer.")),
            fixtures: loadsSample,
            expect: [.shows(TasksID.failure), .shows(TasksID.retry)]
        ),
        Scenario(
            "list-denied", "Access denied", state: TasksState(list: .denied),
            fixtures: TasksFixtures(loads: [.items(sample)], grantsAccess: false),
            steps: [.send(.requestAccess), .advance(300)],
            expect: [.shows(TasksID.denied), .shows(TasksID.requestAccess)]
        ),
        Scenario(
            "recovery", "Fails, then recovers on retry", state: TasksState(list: .loading),
            fixtures: failsOnce,
            steps: [.send(.refresh), .advance(300), .send(.refresh), .advance(299)],
            expect: [.shows(TasksID.loading), .hides(TasksID.failure)]
        ),
        Scenario(
            "recovered", "Recovered after retry", state: TasksState(list: .loading),
            fixtures: failsOnce,
            steps: [.send(.refresh), .advance(300), .send(.refresh), .advance(300)],
            expect: [.items(role: "row", ids: sample.map(\.id)), .hides(TasksID.failure)]
        ),
        Scenario(
            "access-granted", "Access granted, then loaded", state: TasksState(list: .denied),
            fixtures: loadsSample,
            steps: [.send(.requestAccess), .advance(600)],
            expect: [.items(role: "row", ids: sample.map(\.id))]
        ),
        Scenario(
            "add-task", "Adds a task", state: TasksState(list: .loaded(sample)),
            fixtures: loadsSample,
            steps: [.send(.edit(text: "Water the plants")), .send(.add)],
            expect: [.items(role: "row", ids: sample.map(\.id) + ["task-1"])]
        ),
        Scenario(
            "detail", "A task opened", state: TasksState(path: [.detail("task-groceries")], list: .loaded(sample)),
            fixtures: loadsSample,
            expect: [.screen("detail"), .shows(TasksID.toggle)]
        ),
        Scenario(
            "complete-task", "Opens a task, completes it, goes back", state: TasksState(list: .loaded(sample)),
            fixtures: loadsSample,
            steps: [.send(.open(id: "task-report")), .send(.toggle(id: "task-report")), .send(.back)],
            expect: [.screen("list"), .shows("task-report")]
        ),
        Scenario(
            "settings", "Settings", state: TasksState(path: [.settings], list: .loaded(sample)),
            fixtures: loadsSample,
            expect: [.screen("settings")]
        ),
        Scenario(
            "compose", "A new task, in a sheet over the list", state: TasksState(list: .loaded(sample), sheet: .compose),
            fixtures: loadsSample,
            expect: [.screen("list"), .shows(TasksID.due)]
        ),
    ]

    /// The view a scenario shows after its steps: what a preview draws.
    @MainActor
    public static func preview(_ id: String) -> some View {
        let scenario = scenarios.first { $0.id == id }!
        return view(scenario.shown) { _ in }
    }
}

#Preview("Three tasks") { Tasks.preview("list-loaded") }
#Preview("Empty") { Tasks.preview("list-empty") }
#Preview("Failure") { Tasks.preview("list-failure") }
#Preview("Denied") { Tasks.preview("list-denied") }
#Preview("Detail") { Tasks.preview("detail") }
