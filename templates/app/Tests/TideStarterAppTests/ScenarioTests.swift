import Foundation
import SwiftUI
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

    /// Add asks for nothing first: it adds an untitled item and opens it,
    /// and what is typed is its title at once, with no Save.
    func testAddingOpensAnUntitledItemWhoseTitleAppliesAsTyped() {
        var run = TideStarter.scenarios.first { $0.id == "list-loaded" }!.start
        run.send(.add)
        XCTAssertEqual(run.state.path, [.detail("item-1")])
        XCTAssertEqual(run.state.items, TideStarter.sample + [Item("item-1", "")])
        run.send(.editTitle(text: "Milk"))
        XCTAssertEqual(run.state.items.last, Item("item-1", "Milk"))
    }

    func testAddingWhileAnItemIsOpenOpensTheNewOneInItsPlace() {
        var run = TideStarter.scenarios.first { $0.id == "detail" }!.start
        run.send(.add)
        XCTAssertEqual(run.state.path, [.detail("item-1")])
    }

    /// An item left with a blank title goes, as a list app drops a new row
    /// left empty; one with a title stays.
    func testAnItemLeftUntitledGoes() {
        var run = TideStarter.scenarios.first { $0.id == "list-loaded" }!.start
        run.send(.add)
        run.send(.editTitle(text: "  "))
        run.send(.back)
        XCTAssertEqual(run.state.items, TideStarter.sample)
        run.send(.add)
        run.send(.open(id: "item-first"))
        XCTAssertEqual(run.state.items, TideStarter.sample, "opening another leaves it too")
    }

    func testOpeningAnItemTheListDoesNotHoldChangesNothing() {
        var run = TideStarter.scenarios.first { $0.id == "list-loaded" }!.start
        run.send(.open(id: "gone"))
        XCTAssertEqual(run.state.path, [])
    }

    #if os(macOS)
    /// A row selected in the sidebar opens in place of the one opened.
    @MainActor
    func testSelectingAnotherRowOfTheSidebarOpensItsItem() throws {
        var sent: [AppAction] = []
        let items = TideStarter.sample
        let window = NSWindow(
            contentRect: NSRect(x: -20_000, y: -20_000, width: 300, height: 400),
            styleMask: [.titled], backing: .buffered, defer: false
        )
        window.isReleasedWhenClosed = false
        window.contentView = NSHostingView(rootView: ItemListScreen(list: .loaded(items), sidebar: true, selected: items[0].id) { sent.append($0) })
        window.orderBack(nil)
        defer { window.close() }
        func table(_ view: NSView?) -> NSTableView? {
            (view as? NSTableView) ?? view?.subviews.lazy.compactMap(table).first
        }
        func wait(_ done: () -> Bool) {
            let end = Date().addingTimeInterval(5)
            while Date() < end, !done() { RunLoop.main.run(until: Date().addingTimeInterval(0.02)) }
        }
        wait { table(window.contentView)?.selectedRow ?? -1 >= 0 }
        let rows = try XCTUnwrap(table(window.contentView))
        rows.selectRowIndexes([rows.selectedRow + 1], byExtendingSelection: false)
        wait { !sent.isEmpty }
        XCTAssertEqual(sent, [.open(id: items[1].id)])
    }

    /// The untitled item opens with the cursor in its title; a titled one
    /// takes no focus.
    @MainActor
    func testOnlyAnUntitledItemOpensWithTheCursorInItsTitle() {
        func editing(_ item: Item) -> Bool {
            let window = NSWindow(
                contentRect: NSRect(x: -20_000, y: -20_000, width: 700, height: 400),
                styleMask: [.titled], backing: .buffered, defer: false
            )
            window.isReleasedWhenClosed = false
            window.contentView = NSHostingView(rootView: ItemDetailScreen(item: item) { _ in })
            window.orderBack(nil)
            defer { window.close() }
            let end = Date().addingTimeInterval(item.title.isEmpty ? 5 : 0.5)
            while Date() < end, !(window.firstResponder is NSTextView) {
                RunLoop.main.run(until: Date().addingTimeInterval(0.02))
            }
            return window.firstResponder is NSTextView
        }
        XCTAssertTrue(editing(Item("item-1", "")))
        XCTAssertFalse(editing(TideStarter.sample[0]))
    }
    #endif

    func testTheAddedScenarioNamesItsItem() {
        let run = TideStarter.scenarios.first { $0.id == "add-item" }!.finish
        XCTAssertEqual(run.state.items.last, Item("item-1", TideStarter.added))
    }

    func testEditingRenamesTheOpenedItemAndKeepsItsPlace() {
        let run = TideStarter.scenarios.first { $0.id == "edit-item" }!.finish
        XCTAssertEqual(run.state.items.map(\.id), TideStarter.sample.map(\.id))
        XCTAssertEqual(run.state.items.first?.title, TideStarter.renamed)
        XCTAssertEqual(run.state.items.first?.done, false)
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
