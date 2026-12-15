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

    /// The many items mix done and open ones past the sample's, as a long
    /// list a person keeps does, so a screenshot of it shows both.
    func testTheManyItemsMixDoneAndOpenPastTheSample() {
        let past = TideStarter.many.dropFirst(TideStarter.sample.count)
        XCTAssertTrue(past.contains(where: \.done))
        XCTAssertTrue(past.contains { !$0.done })
    }

    func testScenarioIDsAreUnique() {
        let ids = TideStarter.scenarios.map(\.id)
        XCTAssertEqual(Set(ids).count, ids.count)
    }

    func testAFailedLoadRecoversOnRetry() {
        var run = TideStarter.scenarios.first { $0.id == "recovered" }!.start
        run.send(.refresh)
        run.advance(300)
        XCTAssertEqual(run.state.list, .failed(TideStarter.failure))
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

    /// Add stays enabled at rest: a blank one says, beside the field, what
    /// it lacks, until the user types.
    func testABlankAddSaysWhatItLacksUntilTheUserTypes() {
        var run = TideStarter.scenarios.first { $0.id == "list-loaded" }!.start
        run.send(.add)
        XCTAssertEqual(run.state.missing, StarterID.draft)
        XCTAssertTrue(TideStarter.semantics(of: run.state).contains { $0.id == StarterID.missing })
        run.send(.edit(text: "W"))
        XCTAssertNil(run.state.missing)
    }

    func testEditingRenamesTheOpenedItemAndKeepsItsPlace() {
        let run = TideStarter.scenarios.first { $0.id == "edit-item" }!.finish
        XCTAssertEqual(run.state.items.map(\.id), TideStarter.sample.map(\.id))
        XCTAssertEqual(run.state.items.first?.title, TideStarter.renamed)
        XCTAssertEqual(run.state.items.first?.done, false)
    }

    func testOpeningAnItemStartsItsTitleAsTheDraft() {
        var run = TideStarter.scenarios.first { $0.id == "list-loaded" }!.start
        run.send(.open(id: "item-second"))
        XCTAssertEqual(run.state.titleDraft, TideStarter.sample[1].title)
        XCTAssertTrue(TideStarter.semantics(of: run.state).contains { $0.id == StarterID.titleField })
    }

    func testABlankTitleKeepsTheOldOne() {
        var run = TideStarter.scenarios.first { $0.id == "detail" }!.start
        run.send(.editTitle(text: "  "))
        run.send(.rename)
        XCTAssertEqual(run.state.items, TideStarter.sample)
        XCTAssertEqual(run.state.missing, StarterID.titleField)
    }

    func testTheAppLaunchesOnTheFixtures() {
        var run = TideStarter.launch
        run.send(.refresh)
        run.advance(300)
        XCTAssertEqual(run.state.list, .loaded(TideStarter.sample))
    }

    /// A regular-width iPad pane centres the detail's readable column; a pane
    /// it would nearly fill keeps the system's inset.
    func testTheDetailCentresItsReadableColumnOnlyInAWidePane() {
        XCTAssertEqual(ItemDetailScreen.margin(1032), 236)
        XCTAssertEqual(ItemDetailScreen.margin(640), 40)
        XCTAssertNil(ItemDetailScreen.margin(600))
        XCTAssertNil(ItemDetailScreen.margin(390))
    }

    /// The split view's sidebar keeps its width up to the largest standard
    /// text size, and widens at the accessibility sizes, so a title's words
    /// stay whole beside the check.
    func testTheSidebarWidensOnlyAtAccessibilitySizes() {
        XCTAssertEqual(AppRoot.sidebarWidth(.xxxLarge), AppRoot.sidebarWidth(.large))
        XCTAssertEqual(AppRoot.sidebarWidth(.large).ideal, 280)
        XCTAssertGreaterThan(AppRoot.sidebarWidth(.accessibility1).min, AppRoot.sidebarWidth(.large).max)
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
