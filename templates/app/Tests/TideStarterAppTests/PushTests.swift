import Foundation
import XCTest

@testable import TideStarterApp

final class PushTests: XCTestCase {
    func testEveryFixtureHasAScenarioThatPasses() {
        assertCapability(PushFlow.self, module: "push")
    }

    func testTheSystemIsNeverAskedWithoutConsentOrAccount() {
        for id in ["push-no-consent", "push-signed-out", "push-cancellation"] {
            let run = PushFlow.scenarios.first { $0.id == id }!.finish
            XCTAssertEqual(run.state.prompts, 0, id)
        }
    }

    /// The refused screen names the system's app as the platform does.
    func testARefusalNamesThePlatformsSettingsApp() {
        let run = PushFlow.scenarios.first { $0.id == "push-denial" }!.finish
        let denied = PushFlow.semantics(of: run.state).first { $0.id == PushID.denied }
        #if os(macOS)
        let settings = "System Settings"
        #else
        let settings = "Settings"
        #endif
        XCTAssertEqual(denied?.label, "Notifications are off. Turn them on in \(settings).")
    }

    func testTheTokenIsUploadedForTheAccount() async {
        let client = FixturePushClient(.success)
        let granted = await client.requestAuthorization()
        XCTAssertTrue(granted)
        guard case .token(let token) = await client.register() else { return XCTFail("no token") }
        _ = await client.upload(token: token, for: AccountFixtures.appleAccount)
        let uploaded = await client.uploaded
        XCTAssertEqual(uploaded, [AccountFixtures.appleAccount.id: token])
    }
}
