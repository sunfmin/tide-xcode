import Foundation

/// What the app attaches to feedback when the user allowed diagnostics:
/// versions only, nothing that identifies the user.
public struct Diagnostics: Codable, Equatable, Sendable {
    public var appVersion: String
    public var system: String

    public init(appVersion: String, system: String) {
        self.appVersion = appVersion
        self.system = system
    }

    /// This process's versions.
    public static func current() -> Diagnostics {
        Diagnostics(
            appVersion: Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "unknown",
            system: ProcessInfo.processInfo.operatingSystemVersionString
        )
    }
}

/// A message to support.
public struct Feedback: Codable, Equatable, Sendable {
    public var message: String
    public var diagnostics: Diagnostics?

    /// The feedback the user wrote, with diagnostics only when `consent`
    /// permits them.
    public init(message: String, consent: ConsentState, diagnostics: Diagnostics) {
        self.message = message
        self.diagnostics = consent.permits(.diagnostics) ? diagnostics : nil
    }
}

/// What submitting answers.
public enum SupportOutcome: Codable, Equatable, Sendable {
    case sent(ticket: String)
    case failed(String)
}

/// Where feedback goes: the module's replaceable dependency.
public protocol SupportClient: Sendable {
    func submit(_ feedback: Feedback) async -> SupportOutcome
}

/// The live client: a JSON POST to `SUPPORT_ENDPOINT`, from the
/// environment. Apple asks for a way to reach support from the app and the
/// store listing: https://developer.apple.com/app-store/review/guidelines/#support
public struct LiveSupportClient: SupportClient {
    let endpoint: URL?

    public init(endpoint: URL? = Configuration.value("SUPPORT_ENDPOINT").flatMap(URL.init(string:))) {
        self.endpoint = endpoint
    }

    public func submit(_ feedback: Feedback) async -> SupportOutcome {
        guard let endpoint else { return .failed("Support is not configured: set SUPPORT_ENDPOINT.") }
        var request = URLRequest(url: endpoint)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        do {
            request.httpBody = try JSONEncoder().encode(feedback)
            let (data, response) = try await URLSession.shared.data(for: request)
            guard let status = (response as? HTTPURLResponse)?.statusCode, (200..<300).contains(status) else {
                return .failed("Support did not take the message.")
            }
            return .sent(ticket: String(decoding: data, as: UTF8.self))
        } catch {
            return .failed(error.localizedDescription)
        }
    }
}

/// Support's fixtures, and the consent the user gave: what each submission
/// answers in turn (the last one again once the others are used).
public struct SupportFixtures: Codable, Equatable, Sendable {
    public var consent: ConsentState
    public var submissions: [SupportOutcome]
    public var diagnostics: Diagnostics
    public var latency: Int

    public init(consent: ConsentState, submissions: [SupportOutcome], latency: Int = 300) {
        self.consent = consent
        self.submissions = submissions
        self.diagnostics = Diagnostics(appVersion: "1.0.0", system: "Version 26.0 (Build 25A000)")
        self.latency = latency
    }

    static let decided = Date(timeIntervalSince1970: 1_767_258_000)

    public static let success = SupportFixtures(consent: .decided(granted: [.diagnostics], at: decided), submissions: [.sent(ticket: "T-1")])
    /// The user closes the form: the outcome is never asked for.
    public static let cancellation = success
    /// Diagnostics refused: the message goes without them.
    public static let denial = SupportFixtures(consent: .decided(granted: [], at: decided), submissions: [.sent(ticket: "T-2")])
    public static let recovery = SupportFixtures(
        consent: .decided(granted: [.diagnostics], at: decided),
        submissions: [.failed("You are offline. Your message is kept."), .sent(ticket: "T-3")]
    )

    public static func of(_ fixture: FixtureCase) -> SupportFixtures {
        switch fixture {
        case .success: return success
        case .cancellation: return cancellation
        case .denial: return denial
        case .recovery: return recovery
        }
    }

    mutating func next() -> SupportOutcome {
        submissions.count > 1 ? submissions.removeFirst() : (submissions.first ?? .failed("no answer"))
    }
}

/// The client on its fixtures, recording what it was sent.
public actor FixtureSupportClient: SupportClient {
    public private(set) var fixtures: SupportFixtures
    public private(set) var received: [Feedback] = []

    public init(_ fixtures: SupportFixtures) { self.fixtures = fixtures }

    public func submit(_ feedback: Feedback) async -> SupportOutcome {
        let outcome = fixtures.next()
        if case .sent = outcome { received.append(feedback) }
        return outcome
    }
}
