import Foundation

/// A property's value, of the types a tracking plan names.
public enum AnalyticsValue: Codable, Equatable, Sendable {
    case string(String)
    case integer(Int)
    case number(Double)
    case boolean(Bool)
}

/// An event as it is sent: its plan name, properties and time.
public struct SentEvent: Codable, Equatable, Sendable {
    public var name: String
    public var properties: [String: AnalyticsValue]
    public var at: Date

    public init(_ event: AnalyticsEvent, at: Date) {
        self.name = event.name
        self.properties = event.properties
        self.at = at
    }
}

/// The events waiting to be sent, gated by consent: an event the user has
/// not allowed (no decision yet, or analytics refused) is dropped at once,
/// never queued for later. Apple: https://developer.apple.com/app-store/user-privacy-and-data-use/
public struct AnalyticsQueue: Codable, Equatable, Sendable {
    public private(set) var waiting: [SentEvent] = []
    public private(set) var dropped = 0

    public init() {}

    /// Queues `event` when `consent` permits analytics; answers whether it did.
    @discardableResult
    public mutating func track(_ event: AnalyticsEvent, at: Date, consent: ConsentState) -> Bool {
        guard consent.permits(.analytics) else {
            dropped += 1
            return false
        }
        waiting.append(SentEvent(event, at: at))
        return true
    }

    /// Forgets what waits: the user withdrew consent.
    public mutating func withdraw() { waiting.removeAll() }

    /// Takes what waits, to send it.
    public mutating func take() -> [SentEvent] {
        defer { waiting.removeAll() }
        return waiting
    }

    /// Puts back a batch that failed to send, ahead of anything since.
    public mutating func putBack(_ batch: [SentEvent]) { waiting.insert(contentsOf: batch, at: 0) }
}

/// Where events go: the module's replaceable dependency.
public protocol AnalyticsSink: Sendable {
    func deliver(_ events: [SentEvent]) async throws
}

/// The live sink: a JSON POST to `ANALYTICS_ENDPOINT`, from the environment.
public struct HTTPAnalyticsSink: AnalyticsSink {
    let endpoint: URL

    public init(endpoint: URL) { self.endpoint = endpoint }

    public static func configured() -> HTTPAnalyticsSink? {
        Configuration.value("ANALYTICS_ENDPOINT").flatMap(URL.init(string:)).map(HTTPAnalyticsSink.init(endpoint:))
    }

    public func deliver(_ events: [SentEvent]) async throws {
        var request = URLRequest(url: endpoint)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        request.httpBody = try encoder.encode(events)
        let (_, response) = try await URLSession.shared.data(for: request)
        guard let status = (response as? HTTPURLResponse)?.statusCode, (200..<300).contains(status) else {
            throw AnalyticsError.notDelivered
        }
    }
}

public enum AnalyticsError: Error, Equatable {
    case notDelivered
}

/// The tracker the app calls: the queue, the consent it reads, and a sink.
public actor Analytics {
    public private(set) var queue = AnalyticsQueue()
    let sink: any AnalyticsSink
    let consent: @Sendable () async -> ConsentState

    public init(sink: any AnalyticsSink, consent: @escaping @Sendable () async -> ConsentState) {
        self.sink = sink
        self.consent = consent
    }

    @discardableResult
    public func track(_ event: AnalyticsEvent, at: Date = Date()) async -> Bool {
        queue.track(event, at: at, consent: await consent())
    }

    /// Sends what waits; a failed batch waits for the next flush.
    public func flush() async throws {
        let batch = queue.take()
        guard !batch.isEmpty else { return }
        do {
            try await sink.deliver(batch)
        } catch {
            queue.putBack(batch)
            throw error
        }
    }
}

/// The sink's fixtures, and the consent the user gave: what each delivery
/// answers in turn (the last one again once the others are used).
public struct AnalyticsFixtures: Codable, Equatable, Sendable {
    public var consent: ConsentState
    public var deliveries: [Bool]
    public var latency: Int

    public init(consent: ConsentState, deliveries: [Bool] = [true], latency: Int = 200) {
        self.consent = consent
        self.deliveries = deliveries
        self.latency = latency
    }

    static let decided = Date(timeIntervalSince1970: 1_767_258_000)

    public static let success = AnalyticsFixtures(consent: .decided(granted: [.analytics], at: decided))
    /// The user dismissed the consent prompt: no decision.
    public static let cancellation = AnalyticsFixtures(consent: .undecided)
    public static let denial = AnalyticsFixtures(consent: .decided(granted: [], at: decided))
    public static let recovery = AnalyticsFixtures(consent: .decided(granted: [.analytics], at: decided), deliveries: [false, true])

    public static func of(_ fixture: FixtureCase) -> AnalyticsFixtures {
        switch fixture {
        case .success: return success
        case .cancellation: return cancellation
        case .denial: return denial
        case .recovery: return recovery
        }
    }

    mutating func nextDelivery() -> Bool {
        deliveries.count > 1 ? deliveries.removeFirst() : (deliveries.first ?? true)
    }
}

/// The sink on its fixtures, recording what it was delivered.
public actor FixtureAnalyticsSink: AnalyticsSink {
    public private(set) var fixtures: AnalyticsFixtures
    public private(set) var delivered: [SentEvent] = []

    public init(_ fixtures: AnalyticsFixtures) { self.fixtures = fixtures }

    public func deliver(_ events: [SentEvent]) async throws {
        guard fixtures.nextDelivery() else { throw AnalyticsError.notDelivered }
        delivered += events
    }
}
