import SwiftUI
import TideScene

/// The privacy choice: asked before anything is collected, kept by the
/// store, and the gate every collector passes. An event before the choice,
/// or of a purpose refused, is dropped, never queued.
public enum ConsentFlow: Prototype {
    public struct State: Codable, Equatable {
        public enum Phase: Codable, Equatable {
            case asking
            case saving(ConsentState)
            case decided
            case dismissed
            case failed(ConsentState, reason: String)
        }

        public var consent: ConsentState
        public var phase: Phase
        /// The events that passed the gate, in order: what was sent.
        public var sent: [String]
        public var dropped: Int

        public init(consent: ConsentState = .undecided, phase: Phase = .asking, sent: [String] = [], dropped: Int = 0) {
            self.consent = consent
            self.phase = phase
            self.sent = sent
            self.dropped = dropped
        }
    }

    public enum Action: Codable, Equatable {
        case acceptAll
        case rejectAll
        case dismiss
        /// Asks again, once dismissed.
        case choose
        case retry
        case saved(ok: Bool)
        /// Something asks to collect `event` for `purpose`.
        case collect(event: String, purpose: ConsentPurpose)
    }

    public static let name = "Consent"

    public static func screen(of state: State) -> String { "consent" }

    public static func reduce(_ state: inout State, _ action: Action, _ world: inout World<Action, ConsentFixtures>) {
        switch action {
        case .acceptAll:
            save(&state, .decided(granted: Set(ConsentPurpose.allCases), at: world.date), &world)
        case .rejectAll:
            save(&state, .decided(granted: [], at: world.date), &world)
        case .dismiss:
            state.phase = .dismissed
        case .choose:
            if state.phase == .dismissed { state.phase = .asking }
        case .retry:
            if case .failed(let choice, _) = state.phase { save(&state, choice, &world) }
        case .saved(ok: let ok):
            guard case .saving(let choice) = state.phase else { return }
            if ok {
                state.consent = choice
                state.phase = .decided
            } else {
                state.phase = .failed(choice, reason: "Your choice could not be saved.")
            }
        case .collect(event: let event, purpose: let purpose):
            if state.consent.permits(purpose) { state.sent.append(event) } else { state.dropped += 1 }
        }
    }

    private static func save(_ state: inout State, _ choice: ConsentState, _ world: inout World<Action, ConsentFixtures>) {
        state.phase = .saving(choice)
        world.schedule(.saved(ok: world.fixtures.nextSave()), after: world.fixtures.latency)
    }

    public static func semantics(of state: State) -> [SemanticItem] {
        var shown = [SemanticItem(ConsentID.title, role: "title", label: "Privacy Choices")]
        switch state.phase {
        case .asking:
            shown.append(SemanticItem(ConsentID.explain, role: "banner", label: "Choose what this app may collect. Nothing is collected until you choose."))
            shown.append(SemanticItem(ConsentID.accept, role: "choice", label: "Allow All"))
            shown.append(SemanticItem(ConsentID.reject, role: "choice", label: "Allow None"))
            shown.append(SemanticItem(ConsentID.dismiss, role: "button", label: "Not Now"))
        case .saving:
            shown.append(SemanticItem(ConsentID.saving, role: "banner", label: "Saving your choice"))
        case .decided:
            shown.append(state.consent.permits(.analytics)
                ? SemanticItem(ConsentID.granted, role: "banner", label: "You allowed collection.")
                : SemanticItem(ConsentID.denied, role: "banner", label: "Nothing is collected."))
        case .dismissed:
            shown.append(SemanticItem(ConsentID.undecided, role: "banner", label: "Nothing is collected until you choose."))
            shown.append(SemanticItem(ConsentID.choose, role: "button", label: "Choose Now"))
        case .failed(_, let reason):
            shown.append(SemanticItem(ConsentID.failure, role: "banner", label: reason))
            shown.append(SemanticItem(ConsentID.retry, role: "button", label: "Try Again"))
        }
        shown += state.sent.enumerated().map { SemanticItem("\(ConsentID.sent).\($0.offset)", role: "row", label: $0.element) }
        return shown
    }

    @MainActor
    public static func view(_ state: State, send: @escaping (Action) -> Void) -> some View {
        CapabilityScreen(semantics(of: state), symbol: "hand.raised") { id in
            switch id {
            case ConsentID.accept: send(.acceptAll)
            case ConsentID.reject: send(.rejectAll)
            case ConsentID.dismiss: send(.dismiss)
            case ConsentID.choose: send(.choose)
            case ConsentID.retry: send(.retry)
            default: break
            }
        }
    }

    static let opened = Action.collect(event: "app_opened", purpose: .analytics)

    /// One scenario on each fixture: the decision, and that nothing passes
    /// the gate before it.
    public static let scenarios: [Scenario<ConsentFlow>] = [
        Scenario(
            "consent-success", "Allows all, then an event is sent", state: State(), fixtures: .success,
            steps: [.send(opened), .send(.acceptAll), .advance(200), .send(opened)],
            expect: [.shows(ConsentID.granted), .items(role: "row", ids: ["\(ConsentID.sent).0"])]
        ),
        Scenario(
            "consent-cancellation", "Not now: nothing is collected", state: State(), fixtures: .cancellation,
            steps: [.send(opened), .send(.dismiss), .send(opened)],
            expect: [.shows(ConsentID.undecided), .items(role: "row", ids: [])]
        ),
        Scenario(
            "consent-denial", "Allows none: nothing is collected", state: State(), fixtures: .denial,
            steps: [.send(.rejectAll), .advance(200), .send(opened)],
            expect: [.shows(ConsentID.denied), .items(role: "row", ids: [])]
        ),
        Scenario(
            "consent-recovery", "The choice fails to save, then saves on retry", state: State(), fixtures: .recovery,
            steps: [.send(.acceptAll), .advance(200), .send(.retry), .advance(200)],
            expect: [.shows(ConsentID.granted), .hides(ConsentID.failure)]
        ),
    ]
}

/// The consent screen's semantic IDs.
public enum ConsentID {
    public static let title = "consent.title"
    public static let explain = "consent.explain"
    public static let accept = "consent.accept"
    public static let reject = "consent.reject"
    public static let dismiss = "consent.dismiss"
    public static let saving = "consent.saving"
    public static let granted = "consent.granted"
    public static let denied = "consent.denied"
    public static let undecided = "consent.undecided"
    public static let choose = "consent.choose"
    public static let failure = "consent.failure"
    public static let retry = "consent.retry"
    public static let sent = "consent.sent"
}
