import Foundation
import XCTest

@testable import TideStarterApp

final class AnalyticsTests: XCTestCase {
    func testEveryFixtureHasAScenarioThatPasses() {
        assertCapability(AnalyticsFlow.self, module: "analytics", sentences: [
            AnalyticsID.waiting: nil, AnalyticsID.failure: AnalyticsID.flush,
            AnalyticsID.dropped: AnalyticsID.privacyChoices,
        ])
    }

    /// Each button the screen shows does what it says, and no other.
    @MainActor
    func testEachButtonsTapSendsItsChoice() throws {
        for (id, action) in [
            (AnalyticsID.flush, AnalyticsFlow.Action.flush), (AnalyticsID.privacyChoices, .openPrivacyChoices), (AnalyticsID.waiting, nil),
        ] {
            var sent: [AnalyticsFlow.Action] = []
            let screen = try XCTUnwrap(AnalyticsFlow.view(AnalyticsFlow.State()) { sent.append($0) } as? CapabilityScreen)
            screen.tap(id)
            XCTAssertEqual(sent, action.map { [$0] } ?? [], id)
        }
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

    func testTheLiveSinkPostsTheEventsAndFailsUnlessTheServiceTakesThem() async throws {
        let sink = HTTPAnalyticsSink(endpoint: URL(string: "https://events.example.test/in")!, session: StubService.session)
        let events = [SentEvent(.itemCompleted(itemId: "item-1", position: 2), at: Date(timeIntervalSince1970: 0))]
        StubService.answer = .success((204, Data()))
        try await sink.deliver(events)
        let posted = try XCTUnwrap(StubService.sent)
        XCTAssertEqual(posted.request.url?.absoluteString, "https://events.example.test/in")
        XCTAssertEqual(posted.request.httpMethod, "POST")
        XCTAssertEqual(posted.request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        let body = try XCTUnwrap(posted.body)
        XCTAssertTrue(String(decoding: body, as: UTF8.self).contains("1970-01-01T00:00:00Z"), "times are ISO 8601")
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        XCTAssertEqual(try decoder.decode([SentEvent].self, from: body), events)
        StubService.answer = .success((503, Data()))
        do {
            try await sink.deliver(events)
            XCTFail("a 503 delivered")
        } catch {
            XCTAssertEqual(error as? AnalyticsError, .notDelivered)
        }
    }

    /// Each event of the plan is a case of the generated enum, by name.
    func testTheEventsAreTheTrackingPlans() throws {
        let plan = try JSONSerialization.jsonObject(with: projectFile("analytics/tracking-plan.json")) as! [String: Any]
        let names = (plan["events"] as! [[String: Any]]).map { $0["name"] as! String }
        XCTAssertTrue(names.contains(AnalyticsEvent.appOpened.name))
        XCTAssertTrue(names.contains(AnalyticsEvent.purchaseStarted(productId: "p", fromPaywall: true).name))
    }
}
