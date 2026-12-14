import Foundation
import TideScene
import XCTest

@testable import HabitStreaksApp

final class ScenarioTests: XCTestCase {
    func testEveryScenarioMeetsItsExpectations() {
        for scenario in HabitStreaks.scenarios {
            XCTAssertEqual(scenario.failures(), [], scenario.id)
        }
    }

    func testScenarioIDsAreUnique() {
        let ids = HabitStreaks.scenarios.map(\.id)
        XCTAssertEqual(Set(ids).count, ids.count)
    }

    func testStreaks() {
        let habit = Habit("h", "H", symbol: "pencil", color: .blue, target: 7, done: [1, 2, 3, 5, 6, 7, 8, 9])
        XCTAssertEqual(habit.currentStreak, 3)
        XCTAssertEqual(habit.bestStreak, 5)
        XCTAssertEqual(habit.completion, 14)
    }

    func testTodayNotDoneKeepsTheStreak() {
        var run = HabitStreaks.scenarios.first { $0.id == "list" }!.start
        let before = run.state.habits[1].currentStreak
        run.send(.toggleToday(id: run.state.habits[1].id))
        XCTAssertEqual(run.state.habits[1].currentStreak, before + 1)
    }

    func testABlankNameAddsNothing() {
        var run = HabitStreaks.scenarios.first { $0.id == "list" }!.start
        run.send(.compose)
        run.send(.editName(text: "   "))
        run.send(.save)
        XCTAssertEqual(run.state.habits, HabitStreaks.sample)
        XCTAssertEqual(run.state.missing, HabitID.nameField)
    }

    func testTargetStaysInAWeek() {
        var run = HabitStreaks.scenarios.first { $0.id == "list" }!.start
        run.send(.compose)
        run.send(.setTarget(9))
        XCTAssertEqual(run.state.draft?.target, 7)
        run.send(.setTarget(0))
        XCTAssertEqual(run.state.draft?.target, 1)
    }

    /// Every string of the catalog has a translation in every locale the
    /// catalog names: `tide-xcode` writes the project's locales into it.
    func testEveryStringIsTranslatedInEveryLocaleOfTheCatalog() throws {
        let url = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Sources/HabitStreaksApp/Localizable.xcstrings")
        let catalog = try JSONSerialization.jsonObject(with: Data(contentsOf: url)) as! [String: Any]
        let strings = catalog["strings"] as! [String: [String: Any]]
        let locales = Set(strings.values.flatMap { ($0["localizations"] as? [String: Any] ?? [:]).keys })
        for (key, entry) in strings {
            let translated = Set((entry["localizations"] as? [String: Any] ?? [:]).keys)
            XCTAssertEqual(translated, locales, key)
        }
    }
}
