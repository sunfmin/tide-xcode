import Foundation
import XCTest

@testable import TideStarterApp

/// The to-do's tick: `Item.done` and the `toggle` action, the row's circle
/// and the opened item's Mark as Done. An app whose items are not ticked (a
/// log, a reference, a plan, a tool of one value) deletes this file whole
/// with them (`tide-xcode help design`); `ScenarioTests` and the tests of
/// the starter's other flows send no tick, so they pass without it.
final class TickTests: XCTestCase, ReadsTheSample {
    func testTickingAnItemFromTheListOpensNothing() {
        var run = TideStarter.scenarios.first { $0.id == "list-loaded" }!.start
        run.send(.toggle(id: third))
        var done = TideStarter.sample.map(\.done)
        done[2].toggle()
        XCTAssertEqual(run.state.items.map(\.done), done)
        XCTAssertEqual(run.state.path, [])
    }

    /// Ticking changes done alone: the item keeps its note and every other
    /// field an app's `Item` gains. The test gives the item its note, so a
    /// sample's first item may have none.
    func testTickingAnItemKeepsEveryOtherField() {
        var run = TideStarter.scenarios.first { $0.id == "list-loaded" }!.start
        var item = TideStarter.sample[0]
        item.note = "A note the tick keeps"
        run.state.list = .loaded([item] + TideStarter.sample.dropFirst())
        run.send(.toggle(id: first))
        var ticked = item
        ticked.done.toggle()
        XCTAssertEqual(run.state.items[0], ticked)
    }
}
