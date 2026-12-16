import Foundation
import XCTest

@testable import TideStarterApp

final class ConsentTests: XCTestCase {
    func testEveryFixtureHasAScenarioThatPasses() {
        assertCapability(ConsentFlow.self, module: "consent", sentences: [
            ConsentID.explain: ConsentID.accept, ConsentID.saving: nil, ConsentID.granted: nil, ConsentID.denied: nil,
            ConsentID.undecided: ConsentID.choose, ConsentID.failure: ConsentID.retry,
        ])
    }

    func testNothingPassesTheGateBeforeTheDecision() {
        XCTAssertTrue(ConsentPurpose.allCases.allSatisfy { !ConsentState.undecided.permits($0) })
        let refused = ConsentState.decided(granted: [], at: Date())
        XCTAssertTrue(ConsentPurpose.allCases.allSatisfy { !refused.permits($0) })
        let some = ConsentState.decided(granted: [.diagnostics], at: Date())
        XCTAssertTrue(some.permits(.diagnostics))
        XCTAssertFalse(some.permits(.analytics))
    }

    func testAnEventBeforeTheDecisionIsDroppedNotQueued() {
        let run = ConsentFlow.scenarios.first { $0.id == "consent-success" }!.finish
        XCTAssertEqual(run.state.dropped, 1)
        XCTAssertEqual(run.state.sent, ["app_opened"])
    }

    func testTheFixtureStoreFailsThenKeepsTheChoice() async throws {
        let store = FixtureConsentStore(.recovery)
        let choice = ConsentState.decided(granted: [.analytics], at: Date(timeIntervalSince1970: 0))
        do {
            try await store.save(choice)
            XCTFail("the first save should fail")
        } catch {}
        try await store.save(choice)
        let loaded = try await store.load()
        XCTAssertEqual(loaded, choice)
    }

    func testTheLiveStoreKeepsTheChoiceInUserDefaults() async throws {
        let defaults = try XCTUnwrap(UserDefaults(suiteName: "tide.consent.test.\(UUID())"))
        let store = LiveConsentStore(defaults: defaults)
        let before = try await store.load()
        XCTAssertEqual(before, .undecided)
        let choice = ConsentState.decided(granted: [.notifications], at: Date(timeIntervalSince1970: 0))
        try await store.save(choice)
        let after = try await store.load()
        XCTAssertEqual(after, choice)
    }
}
