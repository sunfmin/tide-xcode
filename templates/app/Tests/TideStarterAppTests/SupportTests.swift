import Foundation
import XCTest

@testable import TideStarterApp

final class SupportTests: XCTestCase {
    func testEveryFixtureHasAScenarioThatPasses() {
        assertCapability(SupportFlow.self, module: "support")
    }

    func testDiagnosticsGoOnlyWithConsent() {
        let diagnostics = Diagnostics(appVersion: "1.0", system: "test")
        XCTAssertNil(Feedback(message: "m", consent: .undecided, diagnostics: diagnostics).diagnostics)
        XCTAssertNil(Feedback(message: "m", consent: SupportFixtures.denial.consent, diagnostics: diagnostics).diagnostics)
        XCTAssertEqual(Feedback(message: "m", consent: SupportFixtures.success.consent, diagnostics: diagnostics).diagnostics, diagnostics)
    }

    func testAFailedSendKeepsTheDraft() {
        var run = SupportFlow.scenarios.first { $0.id == "support-recovery" }!.start
        run.send(.edit("Hello"))
        run.send(.send)
        run.advance(300)
        XCTAssertEqual(run.state.draft, "Hello")
    }

    func testAnUnconfiguredLiveClientSaysWhatToSet() async {
        let outcome = await LiveSupportClient(endpoint: nil).submit(Feedback(message: "m", consent: .undecided, diagnostics: .current()))
        XCTAssertEqual(outcome, .failed("Support is not configured: set SUPPORT_ENDPOINT."))
    }
}
