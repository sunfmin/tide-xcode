import Foundation
import XCTest

@testable import TideStarterApp

final class PushTests: XCTestCase {
    func testEveryFixtureHasAScenarioThatPasses() {
        assertCapability(PushFlow.self, module: "push", sentences: [
            PushID.needsConsent: PushID.privacyChoices, PushID.needsAccount: PushID.signIn, PushID.explain: PushID.enable,
            PushID.working: nil, PushID.registered: nil, PushID.later: PushID.enable,
            PushID.denied: PushID.openSettings, PushID.failure: PushID.retry,
        ])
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
        let shown = PushFlow.semantics(of: run.state)
        let denied = try XCTUnwrap(shown.first { $0.id == PushID.denied })
        let open = try XCTUnwrap(shown.first { $0.id == PushID.openSettings && $0.role == "button" })
        // The words are the app's to write: only the name in them is held.
        for words in [denied.label, open.label] {
            XCTAssertTrue(words.contains(settings), words)
            XCTAssertEqual(words.contains("System Settings"), settings == "System Settings", words)
        }
        var sent: [PushFlow.Action] = []
        let screen = try XCTUnwrap(PushFlow.view(run.state) { sent.append($0) } as? CapabilityScreen)
        screen.tap(open.id)
        XCTAssertEqual(sent, [.openSettings])
        let refused = run.state
        run.send(.openSettings)
        XCTAssertEqual(run.state, refused)
        XCTAssertEqual(run.world.pending, [])
    }

    /// What another screen of the app settles is the shell's to open: the
    /// flow reports it and changes nothing.
    @MainActor
    func testWithoutConsentOrAccountItOffersTheScreenThatGivesIt() throws {
        for (id, button, action) in [
            ("push-no-consent", PushID.privacyChoices, PushFlow.Action.openPrivacyChoices),
            ("push-signed-out", PushID.signIn, .signIn),
        ] {
            var run = PushFlow.scenarios.first { $0.id == id }!.finish
            var sent: [PushFlow.Action] = []
            let screen = try XCTUnwrap(PushFlow.view(run.state) { sent.append($0) } as? CapabilityScreen)
            screen.tap(button)
            XCTAssertEqual(sent, [action], id)
            let before = run
            run.send(action)
            XCTAssertEqual(run, before, id)
        }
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
