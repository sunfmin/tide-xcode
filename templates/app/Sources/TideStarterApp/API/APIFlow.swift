import SwiftUI
import TideScene

/// Loading from the service through the client `api/openapi.json`
/// generates: each answer decoded as the document declares it.
public enum APIFlow: Prototype {
    public struct State: Codable, Equatable {
        public enum Phase: Codable, Equatable {
            case idle
            case loading
            case loaded([API.Item])
            case cancelled
            case denied
            case failed(String)
        }

        public var phase: Phase
        public init(phase: Phase = .idle) { self.phase = phase }
    }

    public enum Action: Codable, Equatable {
        case load
        case answered(FixtureAnswer)
    }

    public static let name = "API"

    public static func screen(of state: State) -> String { "service" }

    public static func reduce(_ state: inout State, _ action: Action, _ world: inout World<Action, APIFixtures>) {
        switch action {
        case .load:
            state.phase = .loading
            world.schedule(.answered(world.fixtures.next("listItems")), after: world.fixtures.latency)
        case .answered(let answer):
            do {
                state.phase = .loaded(try answer.answer().decode([API.Item].self))
            } catch APIError.cancelled {
                state.phase = .cancelled
            } catch APIError.denied {
                state.phase = .denied
            } catch {
                state.phase = .failed(Self.describe(error))
            }
        }
    }

    static func describe(_ error: Error) -> String {
        switch error as? APIError {
        case .unavailable?: return "The service is unavailable. Try again shortly."
        case .offline?: return "You are offline."
        default: return "The service answered something this app cannot read."
        }
    }

    public static func semantics(of state: State) -> [SemanticItem] {
        var shown = [SemanticItem(APIID.title, role: "title", label: "Service")]
        switch state.phase {
        case .idle:
            shown.append(SemanticItem(APIID.load, role: "button", label: "Load"))
        case .loading:
            shown.append(SemanticItem(APIID.loading, role: "banner", label: "Loading"))
        case .loaded(let items):
            shown += items.map { SemanticItem($0.id, role: "row", label: $0.title) }
        case .cancelled:
            shown.append(SemanticItem(APIID.cancelled, role: "banner", label: "Loading was cancelled."))
            shown.append(SemanticItem(APIID.load, role: "button", label: "Load"))
        case .denied:
            shown.append(SemanticItem(APIID.denied, role: "banner", label: "You are not allowed to see these items."))
        case .failed(let reason):
            shown.append(SemanticItem(APIID.failure, role: "banner", label: reason))
            shown.append(SemanticItem(APIID.retry, role: "button", label: "Try Again"))
        }
        return shown
    }

    @MainActor
    public static func view(_ state: State, send: @escaping (Action) -> Void) -> some View {
        CapabilityScreen(semantics(of: state), symbol: "cloud") { id in
            if id == APIID.load || id == APIID.retry { send(.load) }
        }
    }

    public static let scenarios: [Scenario<APIFlow>] = [
        Scenario(
            "api-success", "Loads the items", state: State(), fixtures: .success,
            steps: [.send(.load), .advance(300)],
            expect: [.items(role: "row", ids: ["item-1", "item-2"])]
        ),
        Scenario(
            "api-cancellation", "The request is cancelled", state: State(), fixtures: .cancellation,
            steps: [.send(.load), .advance(300)],
            expect: [.shows(APIID.cancelled), .items(role: "row", ids: [])]
        ),
        Scenario(
            "api-denial", "The service refuses with 403", state: State(), fixtures: .denial,
            steps: [.send(.load), .advance(300)],
            expect: [.shows(APIID.denied), .items(role: "row", ids: [])]
        ),
        Scenario(
            "api-recovery", "Unavailable once, then loads on retry", state: State(), fixtures: .recovery,
            steps: [.send(.load), .advance(300), .send(.load), .advance(300)],
            expect: [.items(role: "row", ids: ["item-1", "item-2"]), .hides(APIID.failure)]
        ),
    ]
}

/// The service screen's semantic IDs.
public enum APIID {
    public static let title = "api.title"
    public static let load = "api.load"
    public static let loading = "api.loading"
    public static let cancelled = "api.cancelled"
    public static let denied = "api.denied"
    public static let failure = "api.failure"
    public static let retry = "api.retry"
}
