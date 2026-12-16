import Foundation
import UserNotifications
#if canImport(UIKit)
import UIKit
#elseif canImport(AppKit)
import AppKit
#endif

/// What registering for remote notifications answers.
public enum RegistrationOutcome: Codable, Equatable, Sendable {
    /// The APNs device token, as hex.
    case token(String)
    case failed(String)
}

/// Push behind one interface: the module's replaceable dependency. The app
/// asks the system only once the user allowed notifications in the app's
/// privacy choices and is signed in, so the token is tied to an account.
public protocol PushClient: Sendable {
    /// The system's prompt; false when the user refuses or refused before.
    func requestAuthorization() async -> Bool
    func register() async -> RegistrationOutcome
    /// Sends the token to the app's service for `account`.
    func upload(token: String, for account: Account) async -> Bool
}

/// The live client: UserNotifications and APNs registration. The app's
/// delegate hands the token to `LivePushClient.registered(_:)`.
/// Apple: https://developer.apple.com/documentation/usernotifications/registering-your-app-with-apns
/// and https://developer.apple.com/documentation/usernotifications/asking-permission-to-use-notifications
public actor LivePushClient: PushClient {
    public static let shared = LivePushClient()
    private var waiting: CheckedContinuation<RegistrationOutcome, Never>?

    public func requestAuthorization() async -> Bool {
        (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .badge, .sound])) ?? false
    }

    public func register() async -> RegistrationOutcome {
        await withCheckedContinuation { continuation in
            waiting = continuation
            Task { @MainActor in
                #if canImport(UIKit)
                UIApplication.shared.registerForRemoteNotifications()
                #elseif canImport(AppKit)
                NSApplication.shared.registerForRemoteNotifications()
                #endif
            }
        }
    }

    /// The app's own page of the system's notification settings, opened by the
    /// app's shell on `PushFlow.Action.openSettings`.
    @MainActor
    public static func openSettings() {
        #if os(macOS)
        let app = Bundle.main.bundleIdentifier ?? ""
        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.Notifications-Settings.extension?id=\(app)")!)
        #else
        UIApplication.shared.open(URL(string: UIApplication.openNotificationSettingsURLString)!)
        #endif
    }

    /// What the app delegate's `didRegisterForRemoteNotificationsWithDeviceToken`
    /// or `didFailToRegisterForRemoteNotificationsWithError` received.
    public func registered(_ result: Result<Data, Error>) {
        let outcome: RegistrationOutcome
        switch result {
        case .success(let token): outcome = .token(token.map { String(format: "%02x", $0) }.joined())
        case .failure(let error): outcome = .failed(error.localizedDescription)
        }
        waiting?.resume(returning: outcome)
        waiting = nil
    }

    /// A JSON POST to `PUSH_REGISTRATION_ENDPOINT`, from the environment.
    public func upload(token: String, for account: Account) async -> Bool {
        guard let endpoint = LiveConfiguration.value("PUSH_REGISTRATION_ENDPOINT").flatMap(URL.init(string:)) else { return false }
        var request = URLRequest(url: endpoint)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try? JSONEncoder().encode(["token": token, "account": account.id])
        guard let (_, response) = try? await URLSession.shared.data(for: request) else { return false }
        return ((response as? HTTPURLResponse)?.statusCode).map { (200..<300).contains($0) } ?? false
    }
}

/// Push's fixtures, and the consent and account the app has: what the
/// system answers, and what each registration answers in turn.
public struct PushFixtures: Codable, Equatable, Sendable, CapabilityFixtures {
    public var authorizes: Bool
    public var registrations: [RegistrationOutcome]
    public var latency: Int

    public init(authorizes: Bool = true, registrations: [RegistrationOutcome] = [.token("a1b2c3d4")], latency: Int = 300) {
        self.authorizes = authorizes
        self.registrations = registrations
        self.latency = latency
    }

    public static let success = PushFixtures()
    /// The user answers "Not Now" to the app's own question: the system is
    /// never asked.
    public static let cancellation = PushFixtures()
    public static let denial = PushFixtures(authorizes: false)
    public static let recovery = PushFixtures(registrations: [.failed("APNs could not be reached."), .token("a1b2c3d4")])


    mutating func nextRegistration() -> RegistrationOutcome {
        registrations.nextAnswer(or: .failed("no answer"))
    }
}

/// The client on its fixtures, recording each token it uploaded.
public actor FixturePushClient: PushClient {
    public private(set) var fixtures: PushFixtures
    public private(set) var uploaded: [String: String] = [:]
    public private(set) var asked = 0

    public init(_ fixtures: PushFixtures) { self.fixtures = fixtures }

    public func requestAuthorization() async -> Bool {
        asked += 1
        return fixtures.authorizes
    }

    public func register() async -> RegistrationOutcome { fixtures.nextRegistration() }

    public func upload(token: String, for account: Account) async -> Bool {
        uploaded[account.id] = token
        return true
    }
}
