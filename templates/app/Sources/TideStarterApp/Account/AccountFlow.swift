import SwiftUI
import TideScene

/// Signing in and out, with Sign in with Apple and the China login behind
/// one `AccountClient`.
public enum AccountFlow: Prototype {
    public struct State: Codable, Equatable {
        public enum Phase: Codable, Equatable {
            case signedOut
            case signingIn(LoginProvider)
            case signedIn(Account)
            case cancelled
            case denied(String)
            case failed(LoginProvider, reason: String)
        }

        public var phase: Phase

        public init(phase: Phase = .signedOut) { self.phase = phase }

        public var account: Account? {
            if case .signedIn(let account) = phase { return account }
            return nil
        }
    }

    public enum Action: Codable, Equatable {
        case signIn(LoginProvider)
        case answered(SignInOutcome)
        case retry
        case signOut
    }

    public static let name = "Account"

    public static func screen(of state: State) -> String { "account" }

    public static func reduce(_ state: inout State, _ action: Action, _ world: inout World<Action, AccountFixtures>) {
        switch action {
        case .signIn(let provider):
            state.phase = .signingIn(provider)
            world.schedule(.answered(world.fixtures.next(provider)), after: world.fixtures.latency)
        case .answered(let outcome):
            guard case .signingIn(let provider) = state.phase else { return }
            switch outcome {
            case .signedIn(let account): state.phase = .signedIn(account)
            case .cancelled: state.phase = .cancelled
            case .denied(let reason): state.phase = .denied(reason)
            case .failed(let reason): state.phase = .failed(provider, reason: reason)
            }
        case .retry:
            if case .failed(let provider, _) = state.phase { reduce(&state, .signIn(provider), &world) }
        case .signOut:
            state.phase = .signedOut
        }
    }

    public static func semantics(of state: State) -> [SemanticItem] {
        var shown = [SemanticItem(AccountID.title, role: "title", label: "Account")]
        let signIn = [
            SemanticItem(AccountID.apple, role: "choice", label: "Sign in with Apple"),
            SemanticItem(AccountID.china, role: "choice", label: "Sign in with China Login"),
        ]
        switch state.phase {
        case .signedOut:
            shown += signIn
        case .signingIn:
            shown.append(SemanticItem(AccountID.signingIn, role: "banner", label: "Signing in"))
        case .signedIn(let account):
            shown.append(SemanticItem(AccountID.signedIn, role: "banner", label: account.displayName ?? "Signed in"))
            shown.append(SemanticItem(AccountID.signOut, role: "button", label: "Sign Out"))
        case .cancelled:
            shown.append(SemanticItem(AccountID.cancelled, role: "banner", label: "Sign-in was cancelled."))
            shown += signIn
        case .denied(let reason):
            shown.append(SemanticItem(AccountID.denied, role: "banner", label: reason))
            shown += signIn
        case .failed(_, let reason):
            shown.append(SemanticItem(AccountID.failure, role: "banner", label: reason))
            shown.append(SemanticItem(AccountID.retry, role: "button", label: "Try Again"))
        }
        return shown
    }

    @MainActor
    public static func view(_ state: State, send: @escaping (Action) -> Void) -> some View {
        CapabilityScreen(semantics(of: state), symbol: "person.crop.circle") { id in
            switch id {
            case AccountID.apple: send(.signIn(.apple))
            case AccountID.china: send(.signIn(.china))
            case AccountID.retry: send(.retry)
            case AccountID.signOut: send(.signOut)
            default: break
            }
        }
    }

    /// One scenario on each fixture with Sign in with Apple, and the China
    /// login's success, cancellation and denial.
    public static let scenarios: [Scenario<AccountFlow>] = [
        Scenario(
            "account-success", "Signs in with Apple", state: State(), fixtures: .success,
            steps: [.send(.signIn(.apple)), .advance(300)],
            expect: [.shows(AccountID.signedIn), .shows(AccountID.signOut)]
        ),
        Scenario(
            "account-cancellation", "Cancels Sign in with Apple", state: State(), fixtures: .cancellation,
            steps: [.send(.signIn(.apple)), .advance(300)],
            expect: [.shows(AccountID.cancelled), .shows(AccountID.apple), .hides(AccountID.signedIn)]
        ),
        Scenario(
            "account-denial", "Apple refuses a revoked Apple ID", state: State(), fixtures: .denial,
            steps: [.send(.signIn(.apple)), .advance(300)],
            expect: [.shows(AccountID.denied), .hides(AccountID.signedIn)]
        ),
        Scenario(
            "account-recovery", "Fails offline, then signs in on retry", state: State(), fixtures: .recovery,
            steps: [.send(.signIn(.apple)), .advance(300), .send(.retry), .advance(300)],
            expect: [.shows(AccountID.signedIn), .hides(AccountID.failure)]
        ),
        Scenario(
            "account-china-success", "Signs in with the China login", state: State(), fixtures: .success,
            steps: [.send(.signIn(.china)), .advance(300)],
            expect: [.shows(AccountID.signedIn)]
        ),
        Scenario(
            "account-china-cancellation", "Cancels the China login", state: State(), fixtures: .cancellation,
            steps: [.send(.signIn(.china)), .advance(300)],
            expect: [.shows(AccountID.cancelled), .shows(AccountID.china)]
        ),
        Scenario(
            "account-china-denial", "The China login refuses the account", state: State(), fixtures: .denial,
            steps: [.send(.signIn(.china)), .advance(300)],
            expect: [.shows(AccountID.denied), .hides(AccountID.signedIn)]
        ),
    ]
}

/// The account screen's semantic IDs.
public enum AccountID {
    public static let title = "account.title"
    public static let apple = "account.apple"
    public static let china = "account.china"
    public static let signingIn = "account.signing-in"
    public static let signedIn = "account.signed-in"
    public static let signOut = "account.sign-out"
    public static let cancelled = "account.cancelled"
    public static let denied = "account.denied"
    public static let failure = "account.failure"
    public static let retry = "account.retry"
}
