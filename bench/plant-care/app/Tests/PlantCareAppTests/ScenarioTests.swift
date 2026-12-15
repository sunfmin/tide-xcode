import Foundation
import TideScene
import XCTest

@testable import PlantCareApp

final class ScenarioTests: XCTestCase {
    func testEveryScenarioMeetsItsExpectations() {
        for scenario in PlantCare.scenarios {
            XCTAssertEqual(scenario.failures(), [], scenario.id)
        }
    }

    func testScenarioIDsAreUnique() {
        let ids = PlantCare.scenarios.map(\.id)
        XCTAssertEqual(Set(ids).count, ids.count)
    }

    func testAFailedLoadRecoversOnRetry() {
        var run = PlantCare.scenarios.first { $0.id == "recovered" }!.start
        run.send(.refresh)
        run.advance(300)
        XCTAssertEqual(run.state.list, .failed(PlantCare.failure))
        run.send(.refresh)
        run.advance(300)
        XCTAssertEqual(run.state.list, .loaded(PlantCare.sample))
    }

    func testWateringMakesThePlantDueAfterItsInterval() {
        let run = PlantCare.scenarios.first { $0.id == "water-plant" }!.finish
        let plant = run.state.plants.first { $0.id == "plant-monstera" }!
        XCTAssertEqual(plant.daysSinceWatered(on: run.state.today), 0)
        XCTAssertEqual(plant.daysUntilDue(on: run.state.today), plant.interval)
    }

    func testAddingAPlantAppendsItWateredToday() {
        let run = PlantCare.scenarios.first { $0.id == "add-plant" }!.finish
        XCTAssertNil(run.state.adding)
        let added = run.state.plants.last!
        XCTAssertEqual(added.name, PlantCare.added.name)
        XCTAssertEqual(added.wateredDay, run.state.today)
    }

    func testABlankNameAddsNothingAndSaysWhy() {
        var run = PlantCare.scenarios.first { $0.id == "list-loaded" }!.start
        run.send(.startAdding)
        run.send(.add)
        XCTAssertEqual(run.state.plants, PlantCare.sample)
        XCTAssertEqual(run.state.missing, PlantID.nameField)
        XCTAssertTrue(PlantCare.semantics(of: run.state).contains { $0.id == PlantID.missing })
    }

    func testTheIntervalStaysBetweenOneAndSixtyDays() {
        var run = PlantCare.scenarios.first { $0.id == "detail" }!.start
        run.send(.setInterval(id: "plant-monstera", days: 0))
        XCTAssertEqual(run.state.plants.first?.interval, 1)
    }

    func testTheAppLaunchesOnTheFixtures() {
        var run = PlantCare.launch
        run.send(.refresh)
        run.advance(300)
        XCTAssertEqual(run.state.list, .loaded(PlantCare.sample))
    }

    /// Every string of the catalog has a translation in every locale the
    /// catalog names: `tide-xcode` writes the project's locales into it.
    func testEveryStringIsTranslatedInEveryLocaleOfTheCatalog() throws {
        let url = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Sources/PlantCareApp/Localizable.xcstrings")
        let catalog = try JSONSerialization.jsonObject(with: Data(contentsOf: url)) as! [String: Any]
        let strings = catalog["strings"] as! [String: [String: Any]]
        let locales = Set(strings.values.flatMap { ($0["localizations"] as? [String: Any] ?? [:]).keys })
        for (key, entry) in strings {
            let translated = Set((entry["localizations"] as? [String: Any] ?? [:]).keys)
            XCTAssertEqual(translated, locales, key)
        }
    }
}
