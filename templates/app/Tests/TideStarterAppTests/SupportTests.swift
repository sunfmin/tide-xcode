import Foundation
import XCTest

@testable import TideStarterApp

final class SupportTests: XCTestCase {
    func testEveryFixtureHasAScenarioThatPasses() {
        assertCapability(SupportFlow.self, module: "support", sentences: [
            SupportID.failure: SupportID.send, SupportID.sending: nil, SupportID.sent: nil,
            SupportID.diagnostics: nil, SupportID.closed: nil,
        ])
    }

    /// What is typed in the field edits the draft it shows; Send sends, and
    /// Close closes.
    @MainActor
    func testTheFieldEditsTheDraftAndEachButtonsTapSendsItsAction() throws {
        var state = SupportFlow.State()
        state.draft = "Hello"
        var sent: [SupportFlow.Action] = []
        let screen = try XCTUnwrap(SupportFlow.view(state) { sent.append($0) } as? CapabilityScreen)
        let draft = try XCTUnwrap(screen.field?.text)
        XCTAssertEqual(draft.wrappedValue, "Hello")
        draft.wrappedValue = "Hello there"
        screen.tap(SupportID.send)
        screen.tap(SupportID.close)
        XCTAssertEqual(sent, [.edit("Hello there"), .send, .close])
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

    func testTheLiveClientPostsTheFeedbackAndAnswersTheTicketOrWhyNot() async throws {
        let client = LiveSupportClient(endpoint: URL(string: "https://support.example.test/in")!, session: StubService.session)
        let feedback = Feedback(message: "Hello", consent: .undecided, diagnostics: .current())
        StubService.answer = .success((201, Data("T-9".utf8)))
        let sent = await client.submit(feedback)
        XCTAssertEqual(sent, .sent(ticket: "T-9"))
        let posted = try XCTUnwrap(StubService.sent)
        XCTAssertEqual(posted.request.url?.absoluteString, "https://support.example.test/in")
        XCTAssertEqual(posted.request.httpMethod, "POST")
        XCTAssertEqual(posted.request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        XCTAssertEqual(try JSONDecoder().decode(Feedback.self, from: XCTUnwrap(posted.body)), feedback)
        StubService.answer = .success((500, Data()))
        let refused = await client.submit(feedback)
        XCTAssertEqual(refused, .failed("Support did not take the message."))
        StubService.answer = .failure(URLError(.notConnectedToInternet))
        guard case .failed = await client.submit(feedback) else { return XCTFail("offline, yet sent") }
    }

    func testTheFixtureClientRecordsOnlyTheFeedbackItSent() async {
        let client = FixtureSupportClient(.recovery)
        let feedback = Feedback(message: "Hello", consent: .undecided, diagnostics: .current())
        let failed = await client.submit(feedback)
        XCTAssertEqual(failed, .failed("You are offline. Your message is kept."))
        let afterFailure = await client.received
        XCTAssertEqual(afterFailure, [])
        let sent = await client.submit(feedback)
        XCTAssertEqual(sent, .sent(ticket: "T-3"))
        let afterSend = await client.received
        XCTAssertEqual(afterSend, [feedback])
    }
}
