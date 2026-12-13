import Foundation
import TideScene
import XCTest

@testable import TideStarterApp

final class ScenarioTests: XCTestCase {
    func testEveryScenarioMeetsItsExpectations() {
        for scenario in TideStarter.scenarios {
            XCTAssertEqual(scenario.failures(), [], scenario.id)
        }
    }

    func testScenarioIDsAreUnique() {
        let ids = TideStarter.scenarios.map(\.id)
        XCTAssertEqual(Set(ids).count, ids.count)
    }

    func testAFailedLoadRecoversOnRetry() {
        var run = TideStarter.scenarios.first { $0.id == "recovered" }!.start
        run.send(.refresh)
        run.advance(300)
        XCTAssertEqual(run.state.list, .failed("The server did not answer."))
        run.send(.refresh)
        run.advance(300)
        XCTAssertEqual(run.state.list, .loaded(TideStarter.sample))
    }

    func testADeniedPromptKeepsTheListDenied() {
        let run = TideStarter.scenarios.first { $0.id == "list-denied" }!.finish
        XCTAssertEqual(run.state.list, .denied)
        XCTAssertEqual(run.world.pending, [])
    }

    func testABlankDraftAddsNothing() {
        var run = TideStarter.scenarios.first { $0.id == "list-loaded" }!.start
        run.send(.edit(text: "   "))
        run.send(.add)
        XCTAssertEqual(run.state.items, TideStarter.sample)
    }

    func testEditingRenamesTheOpenedItemAndKeepsItsPlace() {
        let run = TideStarter.scenarios.first { $0.id == "edit-item" }!.finish
        XCTAssertEqual(run.state.items.map(\.id), TideStarter.sample.map(\.id))
        XCTAssertEqual(run.state.items.first?.title, "Plan the first two screens")
        XCTAssertEqual(run.state.items.first?.done, false)
    }

    func testOpeningAnItemStartsItsTitleAsTheDraft() {
        var run = TideStarter.scenarios.first { $0.id == "list-loaded" }!.start
        run.send(.open(id: "item-second"))
        XCTAssertEqual(run.state.titleDraft, "Review it on the host")
        XCTAssertTrue(TideStarter.semantics(of: run.state).contains { $0.id == StarterID.titleField })
    }

    func testABlankTitleKeepsTheOldOne() {
        var run = TideStarter.scenarios.first { $0.id == "detail" }!.start
        run.send(.editTitle(text: "  "))
        run.send(.rename)
        XCTAssertEqual(run.state.items, TideStarter.sample)
    }

    /// Each core flow the starter's manifest declares (`tide-xcode new`)
    /// names a scenario the template has.
    func testTheStarterCoreFlowsHaveTheirScenarios() {
        let ids = Set(TideStarter.scenarios.map(\.id))
        for flow in ["add-item", "edit-item", "complete-item"] {
            XCTAssertTrue(ids.contains(flow), flow)
        }
    }

    func testTheAppLaunchesOnTheFixtures() {
        var run = TideStarter.launch
        run.send(.refresh)
        run.advance(300)
        XCTAssertEqual(run.state.list, .loaded(TideStarter.sample))
    }

    /// Every string of the catalog has a translation in every locale the
    /// catalog names: `tide-xcode` writes the project's locales into it.
    func testEveryStringIsTranslatedInEveryLocaleOfTheCatalog() throws {
        let url = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Sources/TideStarterApp/Localizable.xcstrings")
        let catalog = try JSONSerialization.jsonObject(with: Data(contentsOf: url)) as! [String: Any]
        let strings = catalog["strings"] as! [String: [String: Any]]
        let locales = Set(strings.values.flatMap { ($0["localizations"] as? [String: Any] ?? [:]).keys })
        for (key, entry) in strings {
            let translated = Set((entry["localizations"] as? [String: Any] ?? [:]).keys)
            XCTAssertEqual(translated, locales, key)
        }
    }
}
