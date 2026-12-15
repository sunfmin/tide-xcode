import Foundation
import TideScene
import XCTest

@testable import PantryApp

final class ScenarioTests: XCTestCase {
    func testEveryScenarioMeetsItsExpectations() {
        for scenario in Pantry.scenarios {
            XCTAssertEqual(scenario.failures(), [], scenario.id)
        }
    }

    func testScenarioIDsAreUnique() {
        let ids = Pantry.scenarios.map(\.id)
        XCTAssertEqual(Set(ids).count, ids.count)
    }

    func testAFailedLoadRecoversOnRetry() {
        var run = Pantry.scenarios.first { $0.id == "recovered" }!.start
        run.send(.refresh)
        run.advance(300)
        XCTAssertEqual(run.state.list, .failed(Pantry.failure))
        run.send(.refresh)
        run.advance(300)
        XCTAssertEqual(run.state.list, .loaded(Pantry.sample))
    }

    func testADeniedPromptKeepsTheListDenied() {
        let run = Pantry.scenarios.first { $0.id == "list-denied" }!.finish
        XCTAssertEqual(run.state.list, .denied)
        XCTAssertEqual(run.world.pending, [])
    }

    func testABlankNameAddsNothingAndSaysWhy() {
        var run = Pantry.scenarios.first { $0.id == "add-blank" }!.finish
        XCTAssertEqual(run.state.items, Pantry.sample)
        XCTAssertEqual(run.state.missing, PantryID.nameField)
        XCTAssertTrue(Pantry.semantics(of: run.state).contains { $0.id == PantryID.missing })
        run.send(.editName("M"))
        XCTAssertNil(run.state.missing)
    }

    func testAddingKeepsWhatWasTyped() {
        let run = Pantry.scenarios.first { $0.id == "add-item" }!.finish
        let added = run.state.items.first { $0.id == "item-1" }
        XCTAssertEqual(added?.name, Pantry.added.name)
        XCTAssertEqual(added?.quantity, Pantry.added.quantity)
        XCTAssertEqual(added?.expires, Pantry.added.expires)
    }

    func testUsedUpRemovesTheItem() {
        let run = Pantry.scenarios.first { $0.id == "used-up" }!.finish
        XCTAssertFalse(run.state.items.contains { $0.id == "item-yogurt" })
        XCTAssertEqual(run.state.path, [])
    }

    func testFreshness() {
        XCTAssertEqual(Freshness(daysLeft: -1), .expired(days: 1))
        XCTAssertEqual(Freshness(daysLeft: 0), .today)
        XCTAssertEqual(Freshness(daysLeft: 2), .soon(days: 2))
        XCTAssertEqual(Freshness(daysLeft: 3), .fresh(days: 3))
    }

    func testListIsGroupedByLocationSoonestFirst() {
        let state = AppState(list: .loaded(Pantry.sample))
        XCTAssertEqual(state.items(in: .fridge).map(\.id), ["item-yogurt", "item-spinach", "item-milk", "item-cheddar"])
    }

    func testTheAppLaunchesOnTheFixtures() {
        var run = Pantry.launch
        run.send(.refresh)
        run.advance(300)
        XCTAssertEqual(run.state.list, .loaded(Pantry.sample))
    }

    /// Every string of the catalog has a translation in every locale the
    /// catalog names: `tide-xcode` writes the project's locales into it.
    func testEveryStringIsTranslatedInEveryLocaleOfTheCatalog() throws {
        let url = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Sources/PantryApp/Localizable.xcstrings")
        let catalog = try JSONSerialization.jsonObject(with: Data(contentsOf: url)) as! [String: Any]
        let strings = catalog["strings"] as! [String: [String: Any]]
        let locales = Set(strings.values.flatMap { ($0["localizations"] as? [String: Any] ?? [:]).keys })
        for (key, entry) in strings {
            let translated = Set((entry["localizations"] as? [String: Any] ?? [:]).keys)
            XCTAssertEqual(translated, locales, key)
        }
    }
}
