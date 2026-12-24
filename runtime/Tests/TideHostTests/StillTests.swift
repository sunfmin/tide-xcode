import Foundation
@testable import TideHost
import XCTest

/// A frame is drawn once what is shown holds still
/// (docs/adr/0062-the-content-takes-the-wide-place.md): SwiftUI shows an
/// inspector some turns after the state asks for it, in no transition.
final class StillTests: XCTestCase {
    func testAFrameWaitsUntilWhatIsShownHoldsStillAndNotForATransitionAlone() {
        // A stand-in: nothing beside the list for 30 ms, then the inspector,
        // then nothing more; never in a transition.
        let start = Date()
        let shown = { Date().timeIntervalSince(start) < 0.03 ? ["list"] : ["list", "inspector"] }
        XCTAssertTrue(Still.wait(within: 1, still: 0.05, busy: { false }, shown: shown, turn: { usleep(5000) }).held)
        XCTAssertEqual(shown(), ["list", "inspector"], "drawn before the inspector came")
        XCTAssertGreaterThanOrEqual(Date().timeIntervalSince(start), 0.08, "it held still 50 ms after it came")
    }

    func testATransitionIsWaitedOutAndWhatNeverHoldsStillEndsAtTheBound() {
        let start = Date()
        XCTAssertTrue(Still.wait(within: 1, still: 0.01, busy: { Date().timeIntervalSince(start) < 0.05 }, shown: { 0 }, turn: { usleep(5000) }).held)
        XCTAssertGreaterThanOrEqual(Date().timeIntervalSince(start), 0.05)
        var moved = 0
        let bounded = Date()
        XCTAssertFalse(Still.wait(within: 0.1, still: 0.05, busy: { false }, shown: { moved += 1; return moved }, turn: { usleep(5000) }).held)
        XCTAssertLessThan(Date().timeIntervalSince(bounded), 0.5)
    }
}
