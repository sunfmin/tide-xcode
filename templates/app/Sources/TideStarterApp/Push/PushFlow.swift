import SwiftUI
import TideScene

/// Turning on notifications: only with the user's consent and an account,
/// the app's own question first, then the system's, then APNs.
public enum PushFlow: Prototype {
    public struct State: Codable, Equatable {
        public enum Phase: Codable, Equatable {
            case offering
            case asking
            case registering
            case registered(token: String)
            case notNow
            case denied
            case failed(String)
        }

        public var consent: ConsentState
        public var account: Account?
        public var phase: Phase
        /// How many times the system's prompt was shown.
        public var prompts: Int

        public init(consent: ConsentState, account: Account?, phase: Phase = .offering, prompts: Int = 0) {
            self.consent = consent
            self.account = account
            self.phase = phase
            self.prompts = prompts
        }
    }

    public enum Action: Codable, Equatable {
        case enable
        case notNow
        case authorized(Bool)
        case registered(RegistrationOutcome)
        case retry
        /// Opens the app's notification settings: the app's shell does, by
        /// `LivePushClient.openSettings()`, so a prototype's session opens
        /// nothing.
        case openSettings
        /// Opens the app's privacy choices and its sign-in: the app's shell
        /// does, as they are other modules' screens.
        case openPrivacyChoices
        case signIn
    }

    public static let name = "Push"

    // The system's app is System Settings on the Mac, Settings on the iPhone
    // and the iPad.
    #if os(macOS)
    static let settingsApp = "System Settings"
    #else
    static let settingsApp = "Settings"
    #endif

    public static func screen(of state: State) -> String { "notifications" }

    public static func reduce(_ state: inout State, _ action: Action, _ world: inout World<Action, PushFixtures>) {
        switch action {
        case .enable:
            guard state.consent.permits(.notifications), state.account != nil else { return }
            state.phase = .asking
            state.prompts += 1
            world.schedule(.authorized(world.fixtures.authorizes), after: world.fixtures.latency)
        case .notNow:
            state.phase = .notNow
        case .authorized(let granted):
            guard granted else {
                state.phase = .denied
                return
            }
            register(&state, &world)
        case .registered(.token(let token)):
            state.phase = .registered(token: token)
        case .registered(.failed(let reason)):
            state.phase = .failed(reason)
        case .retry:
            if case .failed = state.phase { register(&state, &world) }
        case .openSettings, .openPrivacyChoices, .signIn:
            break
        }
    }

    private static func register(_ state: inout State, _ world: inout World<Action, PushFixtures>) {
        state.phase = .registering
        world.schedule(.registered(world.fixtures.nextRegistration()), after: world.fixtures.latency)
    }

    public static func semantics(of state: State) -> [SemanticItem] {
        var shown = [SemanticItem(PushID.title, role: "title", label: "Notifications")]
        guard state.consent.permits(.notifications) else {
            shown.append(SemanticItem(PushID.needsConsent, role: "banner", label: "Allow notifications in Privacy Choices first."))
            shown.append(SemanticItem(PushID.privacyChoices, role: "button", label: "Privacy Choices"))
            return shown
        }
        guard state.account != nil else {
            shown.append(SemanticItem(PushID.needsAccount, role: "banner", label: "Sign in to get notifications."))
            shown.append(SemanticItem(PushID.signIn, role: "button", label: "Sign In"))
            return shown
        }
        switch state.phase {
        case .offering:
            shown.append(SemanticItem(PushID.explain, role: "banner", label: "Get a notification when an item is shared with you."))
            shown.append(SemanticItem(PushID.enable, role: "button", label: "Turn On Notifications"))
            shown.append(SemanticItem(PushID.notNow, role: "button", label: "Not Now"))
        case .asking, .registering:
            shown.append(SemanticItem(PushID.working, role: "banner", label: "Turning on notifications"))
        case .registered:
            shown.append(SemanticItem(PushID.registered, role: "banner", label: "Notifications are on."))
        case .notNow:
            shown.append(SemanticItem(PushID.later, role: "banner", label: "You can turn notifications on later."))
            shown.append(SemanticItem(PushID.enable, role: "button", label: "Turn On Notifications"))
        case .denied:
            shown.append(SemanticItem(PushID.denied, role: "banner", label: "Notifications are off. Turn them on in \(settingsApp)."))
            shown.append(SemanticItem(PushID.openSettings, role: "button", label: "Open \(settingsApp)"))
        case .failed(let reason):
            shown.append(SemanticItem(PushID.failure, role: "banner", label: reason))
            shown.append(SemanticItem(PushID.retry, role: "button", label: "Try Again"))
        }
        return shown
    }

    @MainActor
    public static func view(_ state: State, send: @escaping (Action) -> Void) -> some View {
        CapabilityScreen(semantics(of: state), symbol: "bell") { id in
            switch id {
            case PushID.enable: send(.enable)
            case PushID.notNow: send(.notNow)
            case PushID.retry: send(.retry)
            case PushID.openSettings: send(.openSettings)
            case PushID.privacyChoices: send(.openPrivacyChoices)
            case PushID.signIn: send(.signIn)
            default: break
            }
        }
    }

    static let allowed = ConsentState.decided(granted: [.notifications], at: Date(timeIntervalSince1970: 1_767_258_000))
    static let ready = State(consent: allowed, account: AccountFixtures.appleAccount)

    public static let scenarios: [Scenario<PushFlow>] = [
        Scenario(
            "push-success", "Turns on notifications for the account", state: ready, fixtures: .success,
            steps: [.send(.enable), .advance(300), .advance(300)],
            expect: [.shows(PushID.registered)]
        ),
        Scenario(
            "push-cancellation", "Not now: the system is never asked", state: ready, fixtures: .cancellation,
            steps: [.send(.notNow)],
            expect: [.shows(PushID.later), .hides(PushID.registered)]
        ),
        Scenario(
            "push-denial", "The user refuses the system's prompt", state: ready, fixtures: .denial,
            steps: [.send(.enable), .advance(300), .send(.openSettings)],
            expect: [.shows(PushID.denied), .shows(PushID.openSettings), .hides(PushID.registered)]
        ),
        Scenario(
            "push-recovery", "Registration fails once, then succeeds on retry", state: ready, fixtures: .recovery,
            steps: [.send(.enable), .advance(600), .send(.retry), .advance(300)],
            expect: [.shows(PushID.registered), .hides(PushID.failure)]
        ),
        Scenario(
            "push-no-consent", "Without consent, nothing is asked", state: State(consent: .undecided, account: AccountFixtures.appleAccount),
            fixtures: .success,
            steps: [.send(.enable), .advance(600), .send(.openPrivacyChoices)],
            expect: [.shows(PushID.needsConsent), .shows(PushID.privacyChoices), .hides(PushID.registered)]
        ),
        Scenario(
            "push-signed-out", "Without an account, nothing is asked", state: State(consent: allowed, account: nil),
            fixtures: .success,
            steps: [.send(.enable), .advance(600), .send(.signIn)],
            expect: [.shows(PushID.needsAccount), .shows(PushID.signIn), .hides(PushID.registered)]
        ),
    ]
}

/// The notifications screen's semantic IDs.
public enum PushID {
    public static let title = "push.title"
    public static let needsConsent = "push.needs-consent"
    public static let needsAccount = "push.needs-account"
    public static let explain = "push.explain"
    public static let enable = "push.enable"
    public static let notNow = "push.not-now"
    public static let working = "push.working"
    public static let registered = "push.registered"
    public static let later = "push.later"
    public static let denied = "push.denied"
    public static let openSettings = "push.open-settings"
    public static let privacyChoices = "push.privacy-choices"
    public static let signIn = "push.sign-in"
    public static let failure = "push.failure"
    public static let retry = "push.retry"
}
