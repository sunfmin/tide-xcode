import Foundation
import TideScene
import XCTest

@testable import TasksApp

final class TasksTests: XCTestCase {
    func testEveryScenarioMeetsItsExpectations() {
        for scenario in Tasks.scenarios {
            XCTAssertEqual(scenario.failures(), [], scenario.id)
        }
    }

    func testAFailedLoadRecoversOnRetryAtTheFixturesLatency() {
        var run = Tasks.scenarios.first { $0.id == "recovery" }!.start
        run.send(.refresh)
        XCTAssertEqual(run.state.list, .loading)
        run.advance(299)
        XCTAssertEqual(run.state.list, .loading)
        run.advance(1)
        XCTAssertEqual(run.state.list, .failed("The server did not answer."))
        run.send(.refresh)
        run.advance(300)
        XCTAssertEqual(run.state.list, .loaded(Tasks.sample))
        XCTAssertEqual(run.world.now, 600)
    }

    func testADeniedUserWhoRefusesStaysDenied() {
        let run = Tasks.scenarios.first { $0.id == "list-denied" }!.finish
        XCTAssertEqual(run.state.list, .denied)
        XCTAssertEqual(run.world.pending, [])
    }

    func testNewTasksTakeTheSameIDsOnEveryRun() {
        let scenario = Tasks.scenarios.first { $0.id == "add-task" }!
        XCTAssertEqual(scenario.finish, scenario.finish)
        XCTAssertEqual(scenario.shown.items.last, TaskItem("task-1", "Water the plants"))
        XCTAssertEqual(scenario.finish.world.date, Date(timeIntervalSince1970: 1_767_258_000))
    }

    func testABlankDraftAddsNothing() {
        var run = Tasks.scenarios.first { $0.id == "list-loaded" }!.start
        run.send(.edit(text: "   "))
        run.send(.add)
        XCTAssertEqual(run.state.items, Tasks.sample)
    }

    func testDeletingTheOpenTaskReturnsToTheList() {
        var run = Tasks.scenarios.first { $0.id == "detail" }!.start
        run.send(.delete(id: "task-groceries"))
        XCTAssertEqual(Tasks.screen(of: run.state), "list")
        XCTAssertFalse(Tasks.semantics(of: run.state).contains { $0.id == "task-groceries" })
    }

    func testOpeningATaskThatIsNotThereStaysOnTheList() {
        var run = Tasks.scenarios.first { $0.id == "list-loaded" }!.start
        run.send(.open(id: "task-missing"))
        XCTAssertEqual(run.state.path, [])
    }

    func testARunReadsBackAsItWasWritten() throws {
        let run = Tasks.scenarios.first { $0.id == "recovery" }!.finish
        let read = try JSONDecoder().decode(Run<Tasks>.self, from: JSONEncoder().encode(run))
        XCTAssertEqual(read, run)
        XCTAssertEqual(read.world.pending.count, 1)
    }

    func testTheCatalogIsGeneratedFromTheScenarios() throws {
        let catalog = Catalog(Tasks.self)
        XCTAssertEqual(catalog.scenarios.map(\.id), Tasks.scenarios.map(\.id))
        XCTAssertEqual(catalog.screens, ["list", "detail", "settings"])
        let steps = catalog.scenarios.first { $0.id == "complete-task" }!.steps
        XCTAssertEqual(steps.first, .object(["send": .object(["open": .object(["id": .string("task-report")])])]))
        XCTAssertEqual(try JSONDecoder().decode(Catalog.self, from: JSONEncoder().encode(catalog)), catalog)
    }

    func testARunWithoutTheDraftNoLongerReads() {
        let run = try! JSONValue(encoding: Tasks.scenarios[0].start)
        guard case .object(var fields) = run, case .object(var state) = fields["state"] else { return XCTFail("run is not an object") }
        state["draft"] = nil
        fields["state"] = .object(state)
        let old = String(decoding: try! JSONEncoder().encode(ModuleRequest(.adopt, run: .object(fields))), as: UTF8.self)
        XCTAssertEqual(Module<Tasks>.answer(old).error, "the run does not read as Tasks's state: no draft at state")
    }

    func testTogglingATaskChangesThatTaskAlone() {
        var run = Tasks.scenarios.first { $0.id == "list-loaded" }!.start
        run.send(.toggle(id: "task-groceries"))
        XCTAssertEqual(run.state.items, [
            TaskItem("task-groceries", "Buy groceries", done: true),
            TaskItem("task-dentist", "Call the dentist", done: true),
            TaskItem("task-report", "Send the quarterly report"),
        ])
    }
}
