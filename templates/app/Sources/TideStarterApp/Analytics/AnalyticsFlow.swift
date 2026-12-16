import SwiftUI
import TideScene

/// Tracking the plan's events through the consent gate, and sending them.
public enum AnalyticsFlow: Prototype {
    public struct State: Codable, Equatable {
        public var queue: AnalyticsQueue
        public var delivered: [SentEvent]
        public var failed: Bool

        public init(queue: AnalyticsQueue = AnalyticsQueue(), delivered: [SentEvent] = [], failed: Bool = false) {
            self.queue = queue
            self.delivered = delivered
            self.failed = failed
        }
    }

    public enum Action: Codable, Equatable {
        case track(AnalyticsEvent)
        case flush
        /// Opens the app's privacy choices: the app's shell does, as they are
        /// the consent module's screen.
        case openPrivacyChoices
        case answered(batch: [SentEvent], delivered: Bool)
    }

    public static let name = "Analytics"

    public static func screen(of state: State) -> String { "analytics" }

    public static func reduce(_ state: inout State, _ action: Action, _ world: inout World<Action, AnalyticsFixtures>) {
        switch action {
        case .track(let event):
            state.queue.track(event, at: world.date, consent: world.fixtures.consent)
        case .flush:
            let batch = state.queue.take()
            guard !batch.isEmpty else { return }
            world.schedule(.answered(batch: batch, delivered: world.fixtures.nextDelivery()), after: world.fixtures.latency)
        case .answered(let batch, let delivered):
            state.failed = !delivered
            if delivered { state.delivered += batch } else { state.queue.putBack(batch) }
        case .openPrivacyChoices:
            break
        }
    }

    public static func semantics(of state: State) -> [SemanticItem] {
        var shown = [
            SemanticItem(AnalyticsID.title, role: "title", label: "Analytics"),
            SemanticItem(AnalyticsID.waiting, role: "banner", label: "\(state.queue.waiting.count) waiting, \(state.queue.dropped) not collected"),
        ]
        if state.failed {
            shown.append(SemanticItem(AnalyticsID.failure, role: "banner", label: "Events could not be sent; they will be sent later."))
        }
        if state.queue.dropped > 0 {
            shown.append(SemanticItem(AnalyticsID.dropped, role: "banner", label: "Collection is off until you allow it."))
            shown.append(SemanticItem(AnalyticsID.privacyChoices, role: "button", label: "Privacy Choices"))
        }
        shown += state.delivered.enumerated().map { SemanticItem("\(AnalyticsID.sent).\($0.offset)", role: "row", label: $0.element.name) }
        shown.append(SemanticItem(AnalyticsID.flush, role: "button", label: "Send Now"))
        return shown
    }

    @MainActor
    public static func view(_ state: State, send: @escaping (Action) -> Void) -> some View {
        CapabilityScreen(semantics(of: state), symbol: "chart.bar") { id in
            switch id {
            case AnalyticsID.flush: send(.flush)
            case AnalyticsID.privacyChoices: send(.openPrivacyChoices)
            default: break
            }
        }
    }

    static let steps: [Step<Action>] = [
        .send(.track(.appOpened)),
        .send(.track(.itemCompleted(itemId: "item-1", position: 0))),
        .send(.flush),
        .advance(200),
    ]

    public static let scenarios: [Scenario<AnalyticsFlow>] = [
        Scenario(
            "analytics-success", "Consent given: the events are sent", state: State(), fixtures: .success,
            steps: steps,
            expect: [.items(role: "row", ids: ["\(AnalyticsID.sent).0", "\(AnalyticsID.sent).1"])]
        ),
        Scenario(
            "analytics-cancellation", "No decision yet: nothing is collected", state: State(), fixtures: .cancellation,
            steps: steps,
            expect: [.items(role: "row", ids: []), .shows(AnalyticsID.dropped)]
        ),
        Scenario(
            "analytics-denial", "Analytics refused: nothing is collected", state: State(), fixtures: .denial,
            steps: steps,
            expect: [.items(role: "row", ids: []), .shows(AnalyticsID.dropped)]
        ),
        Scenario(
            "analytics-recovery", "A failed send keeps the events for the next", state: State(), fixtures: .recovery,
            steps: steps + [.send(.flush), .advance(200)],
            expect: [.items(role: "row", ids: ["\(AnalyticsID.sent).0", "\(AnalyticsID.sent).1"]), .hides(AnalyticsID.failure)]
        ),
    ]
}

/// The analytics screen's semantic IDs.
public enum AnalyticsID {
    public static let title = "analytics.title"
    public static let waiting = "analytics.waiting"
    public static let failure = "analytics.failure"
    public static let dropped = "analytics.dropped"
    public static let privacyChoices = "analytics.privacy-choices"
    public static let sent = "analytics.sent"
    public static let flush = "analytics.flush"
}
