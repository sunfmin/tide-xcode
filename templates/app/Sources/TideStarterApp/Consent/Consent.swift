import Foundation

/// What the app may collect or send, each only once the user allowed it.
/// Apple: https://developer.apple.com/app-store/user-privacy-and-data-use/
public enum ConsentPurpose: String, Codable, CaseIterable, Sendable {
    /// Usage events (the analytics module).
    case analytics
    /// Logs and device details attached to feedback (the support module).
    case diagnostics
    /// Notifications from the app's service (the push module).
    case notifications
}

/// The user's choice: none yet, or the purposes they allowed and when.
public enum ConsentState: Codable, Equatable, Sendable {
    case undecided
    case decided(granted: Set<ConsentPurpose>, at: Date)

    /// Whether `purpose` may collect or send: never before a decision.
    public func permits(_ purpose: ConsentPurpose) -> Bool {
        if case .decided(let granted, _) = self { return granted.contains(purpose) }
        return false
    }
}

/// Where the choice is kept: the module's replaceable dependency.
public protocol ConsentStore: Sendable {
    func load() async throws -> ConsentState
    func save(_ state: ConsentState) async throws
}

/// Why a choice could not be kept.
public struct ConsentStoreError: Error, Equatable {
    public var reason: String
    public init(_ reason: String) { self.reason = reason }
}

/// The live store: the choice in the app's user defaults, on this device.
public struct LiveConsentStore: ConsentStore, @unchecked Sendable {
    let defaults: UserDefaults
    let key: String

    public init(defaults: UserDefaults = .standard, key: String = "tide.consent") {
        self.defaults = defaults
        self.key = key
    }

    public func load() async throws -> ConsentState {
        guard let data = defaults.data(forKey: key) else { return .undecided }
        return try JSONDecoder().decode(ConsentState.self, from: data)
    }

    public func save(_ state: ConsentState) async throws {
        defaults.set(try JSONEncoder().encode(state), forKey: key)
    }
}

/// The store's fixtures: what it holds at the start, and how many saves
/// fail before one succeeds.
public struct ConsentFixtures: Codable, Equatable, Sendable {
    public var stored: ConsentState
    public var saveFailures: Int
    /// Milliseconds a save takes.
    public var latency: Int

    public init(stored: ConsentState = .undecided, saveFailures: Int = 0, latency: Int = 200) {
        self.stored = stored
        self.saveFailures = saveFailures
        self.latency = latency
    }

    public static let success = ConsentFixtures()
    public static let cancellation = ConsentFixtures()
    public static let denial = ConsentFixtures()
    public static let recovery = ConsentFixtures(saveFailures: 1)

    public static func of(_ fixture: FixtureCase) -> ConsentFixtures {
        switch fixture {
        case .success: return success
        case .cancellation: return cancellation
        case .denial: return denial
        case .recovery: return recovery
        }
    }

    /// Whether the next save succeeds, counting it.
    mutating func nextSave() -> Bool {
        if saveFailures > 0 {
            saveFailures -= 1
            return false
        }
        return true
    }
}

/// The store on its fixtures, for previews, tests and the app until it is
/// integrated.
public actor FixtureConsentStore: ConsentStore {
    public private(set) var fixtures: ConsentFixtures

    public init(_ fixtures: ConsentFixtures) { self.fixtures = fixtures }

    public func load() async throws -> ConsentState { fixtures.stored }

    public func save(_ state: ConsentState) async throws {
        guard fixtures.nextSave() else { throw ConsentStoreError("The choice could not be saved.") }
        fixtures.stored = state
    }
}
