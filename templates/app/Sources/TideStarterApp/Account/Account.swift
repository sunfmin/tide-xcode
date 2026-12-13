import AuthenticationServices
import Foundation

/// How the user signs in: Sign in with Apple, or the China-market login the
/// owner links (WeChat, Alipay, a phone number…). An app that offers a
/// third-party login offers Sign in with Apple beside it.
/// Apple: https://developer.apple.com/app-store/review/guidelines/#login-services
public enum LoginProvider: String, Codable, CaseIterable, Sendable {
    case apple
    case china
}

/// A signed-in user, as the app keeps them: a stable ID from the provider.
public struct Account: Codable, Equatable, Sendable {
    public var id: String
    public var provider: LoginProvider
    public var displayName: String?

    public init(id: String, provider: LoginProvider, displayName: String? = nil) {
        self.id = id
        self.provider = provider
        self.displayName = displayName
    }
}

/// What a sign-in answers.
public enum SignInOutcome: Codable, Equatable, Sendable {
    case signedIn(Account)
    /// The user backed out of the provider's sheet.
    case cancelled
    /// The provider refused: the credential is revoked, or the account is
    /// not allowed.
    case denied(String)
    /// It could not be done now: offline, the provider unavailable.
    case failed(String)
}

/// Every provider behind one interface: the module's replaceable
/// dependency.
public protocol AccountClient: Sendable {
    func signIn(with provider: LoginProvider) async -> SignInOutcome
    /// Whether the provider still vouches for `account`: false once the user
    /// revoked it, when the app signs them out.
    func isValid(_ account: Account) async -> Bool
}

/// The China-market login, as the owner links it: its SDK and its app ID
/// (`CHINA_LOGIN_APP_ID`, from the environment, never the project's files).
public protocol ChinaLogin: Sendable {
    func signIn() async -> SignInOutcome
}

/// The China login until the owner links one: it refuses, naming what to
/// set, so a missing integration is diagnosed rather than silent.
public struct UnlinkedChinaLogin: ChinaLogin {
    public init() {}

    public func signIn() async -> SignInOutcome {
        Configuration.value("CHINA_LOGIN_APP_ID") == nil
            ? .failed("China login is not configured: set CHINA_LOGIN_APP_ID and link the provider's SDK.")
            : .failed("China login is configured but no provider SDK is linked.")
    }
}

/// The live client: Sign in with Apple through AuthenticationServices, and
/// the linked China login.
/// Apple: https://developer.apple.com/documentation/authenticationservices/implementing-user-authentication-with-sign-in-with-apple
public struct LiveAccountClient: AccountClient {
    let china: any ChinaLogin

    public init(china: any ChinaLogin = UnlinkedChinaLogin()) { self.china = china }

    public func signIn(with provider: LoginProvider) async -> SignInOutcome {
        switch provider {
        case .apple: return await AppleSignIn().run()
        case .china: return await china.signIn()
        }
    }

    public func isValid(_ account: Account) async -> Bool {
        guard account.provider == .apple else { return true }
        let state = try? await ASAuthorizationAppleIDProvider().credentialState(forUserID: account.id)
        return state == .authorized
    }
}

/// One Sign in with Apple request, its delegate answering once.
@MainActor
final class AppleSignIn: NSObject, ASAuthorizationControllerDelegate {
    private var answer: CheckedContinuation<SignInOutcome, Never>?

    func run() async -> SignInOutcome {
        let request = ASAuthorizationAppleIDProvider().createRequest()
        request.requestedScopes = [.fullName]
        let controller = ASAuthorizationController(authorizationRequests: [request])
        controller.delegate = self
        return await withCheckedContinuation { continuation in
            answer = continuation
            controller.performRequests()
        }
    }

    nonisolated func authorizationController(controller: ASAuthorizationController, didCompleteWithAuthorization authorization: ASAuthorization) {
        let credential = authorization.credential as? ASAuthorizationAppleIDCredential
        let outcome: SignInOutcome = credential.map {
            .signedIn(Account(id: $0.user, provider: .apple, displayName: $0.fullName?.givenName))
        } ?? .failed("Sign in with Apple answered no Apple ID credential.")
        MainActor.assumeIsolated { finish(outcome) }
    }

    nonisolated func authorizationController(controller: ASAuthorizationController, didCompleteWithError error: Error) {
        let code = (error as? ASAuthorizationError)?.code
        let outcome: SignInOutcome = code == .canceled ? .cancelled : .failed(error.localizedDescription)
        MainActor.assumeIsolated { finish(outcome) }
    }

    private func finish(_ outcome: SignInOutcome) {
        answer?.resume(returning: outcome)
        answer = nil
    }
}

/// The providers' fixtures: what each sign-in answers in turn (the last one
/// again once the others are used).
public struct AccountFixtures: Codable, Equatable, Sendable {
    public var apple: [SignInOutcome]
    public var china: [SignInOutcome]
    public var latency: Int

    public init(apple: [SignInOutcome], china: [SignInOutcome], latency: Int = 300) {
        self.apple = apple
        self.china = china
        self.latency = latency
    }

    public static let appleAccount = Account(id: "001234.apple-fixture", provider: .apple, displayName: "Avery")
    public static let chinaAccount = Account(id: "china-fixture-1", provider: .china, displayName: "林")

    public static let success = AccountFixtures(apple: [.signedIn(appleAccount)], china: [.signedIn(chinaAccount)])
    public static let cancellation = AccountFixtures(apple: [.cancelled], china: [.cancelled])
    public static let denial = AccountFixtures(
        apple: [.denied("This Apple ID can no longer sign in to the app.")],
        china: [.denied("The account was refused by the provider.")]
    )
    public static let recovery = AccountFixtures(
        apple: [.failed("The network is offline."), .signedIn(appleAccount)],
        china: [.failed("The network is offline."), .signedIn(chinaAccount)]
    )

    public static func of(_ fixture: FixtureCase) -> AccountFixtures {
        switch fixture {
        case .success: return success
        case .cancellation: return cancellation
        case .denial: return denial
        case .recovery: return recovery
        }
    }

    mutating func next(_ provider: LoginProvider) -> SignInOutcome {
        switch provider {
        case .apple: return Self.take(&apple)
        case .china: return Self.take(&china)
        }
    }

    private static func take(_ answers: inout [SignInOutcome]) -> SignInOutcome {
        answers.count > 1 ? answers.removeFirst() : (answers.first ?? .cancelled)
    }
}

/// The client on its fixtures.
public actor FixtureAccountClient: AccountClient {
    public private(set) var fixtures: AccountFixtures

    public init(_ fixtures: AccountFixtures) { self.fixtures = fixtures }

    public func signIn(with provider: LoginProvider) async -> SignInOutcome { fixtures.next(provider) }

    public func isValid(_ account: Account) async -> Bool { true }
}
