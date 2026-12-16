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

    /// The system asks once, so the refused screen offers its settings app, by
    /// the platform's name for it; pressed, the flow leaves it to the shell.
    @MainActor
    func testARefusalOffersThePlatformsSettingsApp() throws {
        var run = PushFlow.scenarios.first { $0.id == "push-denial" }!.finish
        #if os(macOS)
        let settings = "System Settings"
        #else
        let settings = "Settings"
        #endif
        let shown = PushFlow.semantics(of: run.state).filter { $0.role != "title" }
        XCTAssertEqual(shown.map(\.label), ["Notifications are off. Turn them on in \(settings).", "Open \(settings)"])
        var sent: [PushFlow.Action] = []
        let screen = try XCTUnwrap(PushFlow.view(run.state) { sent.append($0) } as? CapabilityScreen)
        screen.tap(try XCTUnwrap(shown.last).id)
        XCTAssertEqual(sent, [.openSettings])
        let refused = run.state
        run.send(.openSettings)
        XCTAssertEqual(run.state, refused)
        XCTAssertEqual(run.world.pending, [])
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
