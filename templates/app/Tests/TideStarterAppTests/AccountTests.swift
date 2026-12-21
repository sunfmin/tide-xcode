import Foundation
import XCTest

@testable import TideStarterApp

final class AccountTests: XCTestCase {
    func testEveryFixtureHasAScenarioThatPasses() {
        assertCapability(AccountFlow.self, module: "account", sentences: [
            AccountID.signingIn: nil, AccountID.signedIn: nil, AccountID.cancelled: AccountID.apple,
            AccountID.denied: AccountID.apple, AccountID.failure: AccountID.retry,
        ])
    }

    /// Each button the screen shows does what it says, and no other.
    @MainActor
    func testEachButtonsTapSendsItsChoice() throws {
        for (id, action) in [
            (AccountID.apple, AccountFlow.Action.signIn(.apple)), (AccountID.china, .signIn(.china)),
            (AccountID.retry, .retry), (AccountID.signOut, .signOut), (AccountID.title, nil),
        ] {
            var sent: [AccountFlow.Action] = []
            let screen = try XCTUnwrap(AccountFlow.view(AccountFlow.State()) { sent.append($0) } as? CapabilityScreen)
            screen.tap(id)
            XCTAssertEqual(sent, action.map { [$0] } ?? [], id)
        }
    }

    /// The account another module is handed is the signed-in one, and
    /// there is none in any other phase.
    func testOnlyASignedInStateHasAnAccount() {
        let account = AccountFixtures.chinaAccount
        XCTAssertEqual(AccountFlow.State(phase: .signedIn(account)).account, account)
        let others: [AccountFlow.State.Phase] = [.signedOut, .signingIn(.apple), .cancelled, .denied("revoked"), .failed(.china, reason: "offline")]
        for phase in others {
            XCTAssertNil(AccountFlow.State(phase: phase).account, "\(phase)")
        }
    }

    func testBothProvidersHaveDeniedAndCancelledFixtures() async {
        for provider in LoginProvider.allCases {
            let cancelled = await FixtureAccountClient(.cancellation).signIn(with: provider)
            XCTAssertEqual(cancelled, .cancelled, provider.rawValue)
            guard case .denied = await FixtureAccountClient(.denial).signIn(with: provider) else {
                return XCTFail("\(provider.rawValue) has no denied fixture")
            }
        }
    }

    func testARetryAfterAFailureSignsIn() async {
        let client = FixtureAccountClient(.recovery)
        guard case .failed = await client.signIn(with: .china) else { return XCTFail("the first sign-in should fail") }
        let second = await client.signIn(with: .china)
        XCTAssertEqual(second, .signedIn(AccountFixtures.chinaAccount))
    }

    func testAnUnlinkedChinaLoginNamesWhatToSet() async {
        guard case .failed(let reason) = await UnlinkedChinaLogin().signIn() else { return XCTFail("an unlinked login signed in") }
        XCTAssertTrue(reason.contains("CHINA_LOGIN_APP_ID") || reason.contains("SDK"), reason)
    }

    func testTheFixturesHoldNoCredential() throws {
        let encoded = String(decoding: try JSONEncoder().encode([AccountFixtures.success, .denial, .recovery]), as: UTF8.self)
        for secret in ["token", "secret", "password", "Bearer"] {
            XCTAssertFalse(encoded.localizedCaseInsensitiveContains(secret), secret)
        }
    }
}
