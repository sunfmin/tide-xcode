import Foundation
import TideScene
import XCTest

@testable import TideStarterApp

/// The starter's recovery from a failed load, the `recovered` scenario's
/// flow. An app whose core tasks do not name `recovered` deletes this file
/// whole with the scenario (ADR 0093); `ScenarioTests` passes without it.
final class RecoveryTests: XCTestCase {
    func testAFailedLoadRecoversOnRetry() {
        var run = TideStarter.scenarios.first { $0.id == "recovered" }!.start
        run.send(.refresh)
        run.advance(300)
        XCTAssertEqual(run.state.list, .failed(TideStarter.failure))
        run.send(.refresh)
        run.advance(300)
        XCTAssertEqual(run.state.list, .loaded(TideStarter.sample))
    }
}
