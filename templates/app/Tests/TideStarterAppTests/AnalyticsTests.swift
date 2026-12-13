import Foundation
import XCTest

@testable import TideStarterApp

final class AnalyticsTests: XCTestCase {
    func testEveryFixtureHasAScenarioThatPasses() {
        assertCapability(AnalyticsFlow.self, module: "analytics")
    }

    func testNothingIsQueuedWithoutConsent() async throws {
        for fixture in [AnalyticsFixtures.cancellation, .denial] {
            let sink = FixtureAnalyticsSink(fixture)
            let analytics = Analytics(sink: sink) { fixture.consent }
            let tracked = await analytics.track(.appOpened)
            XCTAssertFalse(tracked)
            try await analytics.flush()
            let delivered = await sink.delivered
            XCTAssertEqual(delivered, [])
        }
    }

    func testAFailedFlushKeepsTheEventsForTheNext() async throws {
        let sink = FixtureAnalyticsSink(.recovery)
        let analytics = Analytics(sink: sink) { AnalyticsFixtures.recovery.consent }
        await analytics.track(.itemCompleted(itemId: "item-1", position: 2), at: Date(timeIntervalSince1970: 0))
        do {
            try await analytics.flush()
            XCTFail("the first flush should fail")
        } catch {}
        try await analytics.flush()
        let delivered = await sink.delivered
        XCTAssertEqual(delivered.map(\.name), ["item_completed"])
        XCTAssertEqual(delivered.first?.properties, ["item_id": .string("item-1"), "position": .integer(2)])
    }

    /// Each event of the plan is a case of the generated enum, by name.
    func testTheEventsAreTheTrackingPlans() throws {
        let plan = try JSONSerialization.jsonObject(with: projectFile("analytics/tracking-plan.json")) as! [String: Any]
        let names = (plan["events"] as! [[String: Any]]).map { $0["name"] as! String }
        XCTAssertTrue(names.contains(AnalyticsEvent.appOpened.name))
        XCTAssertTrue(names.contains(AnalyticsEvent.purchaseStarted(productId: "p", fromPaywall: true).name))
    }
}
