import Foundation

/// A repeatable initial state, the steps a flow takes from it and what must
/// then be observable (GLOSSARY.md). Declared once in Swift; previews,
/// tests, the host and the exported catalog all read the same value.
public struct Scenario<P: Prototype> {
    public var id: String
    public var title: String
    public var state: P.State
    public var fixtures: P.Fixtures
    public var steps: [Step<P.Action>]
    public var expect: [Expectation]
    /// The semantic ID of the item its finished frame is scrolled to: what
    /// captures the part of a long form below the screen's edge. None: the
    /// top. The screen follows it by `scrolls(_:)`.
    public var scroll: String?

    public init(
        _ id: String, _ title: String, state: P.State, fixtures: P.Fixtures,
        steps: [Step<P.Action>] = [], expect: [Expectation] = [], scroll: String? = nil
    ) {
        self.id = id
        self.title = title
        self.state = state
        self.fixtures = fixtures
        self.steps = steps
        self.expect = expect
        self.scroll = scroll
    }

    /// The run this scenario starts: its state, on a fresh world.
    public var start: Run<P> {
        Run(state: state, world: World(fixtures: fixtures))
    }

    /// The run once every step has been taken.
    public var finish: Run<P> {
        steps.reduce(into: start) { run, step in run.take(step) }
    }

    /// The scenario's state after its steps: what a preview shows.
    public var shown: P.State { finish.state }

    /// Each expectation that does not hold after the steps, with what was
    /// observed instead; empty when the scenario passes.
    public func failures() -> [String] {
        let run = finish
        return (expect + (scroll.map { [.shows($0)] } ?? [])).compactMap { $0.failure(on: run) }
    }
}

/// One step of a flow.
public enum Step<Action: Codable & Equatable>: Codable, Equatable {
    /// The user asks for `action`.
    case send(Action)
    /// The clock moves on by milliseconds, delivering what falls due.
    case advance(Int)
}

/// What must be observable after a scenario's steps: screen and semantic
/// items, never pixels.
public enum Expectation: Codable, Equatable, Sendable {
    /// The screen shown.
    case screen(String)
    /// The IDs of the items of `role`, in the order shown.
    case items(role: String, ids: [String])
    /// An item with this ID is shown.
    case shows(String)
    /// No item with this ID is shown.
    case hides(String)

    func failure<P: Prototype>(on run: Run<P>) -> String? {
        let items = P.semantics(of: run.state)
        switch self {
        case .screen(let want):
            let got = P.screen(of: run.state)
            return got == want ? nil : "screen is \(got), not \(want)"
        case .items(let role, let want):
            let got = items.filter { $0.role == role }.map(\.id)
            return got == want ? nil : "\(role) items are \(got), not \(want)"
        case .shows(let id):
            return items.contains { $0.id == id } ? nil : "\(id) is not shown"
        case .hides(let id):
            return items.contains { $0.id == id } ? "\(id) is shown" : nil
        }
    }
}

/// A prototype's state on its world: what a session holds.
public struct Run<P: Prototype>: Codable, Equatable {
    public var state: P.State
    public var world: World<P.Action, P.Fixtures>

    public init(state: P.State, world: World<P.Action, P.Fixtures>) {
        self.state = state
        self.world = world
    }

    /// Applies `action`, then whatever it scheduled with no delay.
    public mutating func send(_ action: P.Action) {
        P.reduce(&state, action, &world)
        advance(0)
    }

    /// Moves the clock on by `milliseconds`, applying each action that
    /// falls due, in order, at its due time.
    public mutating func advance(_ milliseconds: Int) {
        let until = world.now + max(0, milliseconds)
        while let due = world.nextDue(by: until) {
            P.reduce(&state, due, &world)
        }
    }

    public mutating func take(_ step: Step<P.Action>) {
        switch step {
        case .send(let action): send(action)
        case .advance(let milliseconds): advance(milliseconds)
        }
    }
}

// Their JSON: one key naming the case, its value beside it, as a client
// writes it by hand: `{"send": {"open": {"id": "task-1"}}}`, `{"advance": 300}`,
// `{"screen": "list"}`, `{"items": {"role": "row", "ids": […]}}`.

private struct CaseKey: CodingKey {
    var stringValue: String
    var intValue: Int? { nil }
    init(_ name: String) { stringValue = name }
    init?(stringValue: String) { self.stringValue = stringValue }
    init?(intValue: Int) { nil }
}

private func onlyCase(_ decoder: Decoder, _ names: [String]) throws -> (KeyedDecodingContainer<CaseKey>, String) {
    let container = try decoder.container(keyedBy: CaseKey.self)
    guard container.allKeys.count == 1, let key = container.allKeys.first, names.contains(key.stringValue) else {
        throw DecodingError.dataCorrupted(.init(codingPath: decoder.codingPath, debugDescription: "expected one key of \(names.joined(separator: ", "))"))
    }
    return (container, key.stringValue)
}

extension Step {
    public init(from decoder: Decoder) throws {
        let (container, name) = try onlyCase(decoder, ["send", "advance"])
        self = name == "send"
            ? .send(try container.decode(Action.self, forKey: CaseKey(name)))
            : .advance(try container.decode(Int.self, forKey: CaseKey(name)))
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CaseKey.self)
        switch self {
        case .send(let action): try container.encode(action, forKey: CaseKey("send"))
        case .advance(let milliseconds): try container.encode(milliseconds, forKey: CaseKey("advance"))
        }
    }
}

extension Expectation {
    private struct Items: Codable {
        var role: String
        var ids: [String]
    }

    public init(from decoder: Decoder) throws {
        let (container, name) = try onlyCase(decoder, ["screen", "items", "shows", "hides"])
        let key = CaseKey(name)
        switch name {
        case "items":
            let items = try container.decode(Items.self, forKey: key)
            self = .items(role: items.role, ids: items.ids)
        case "screen": self = .screen(try container.decode(String.self, forKey: key))
        case "shows": self = .shows(try container.decode(String.self, forKey: key))
        default: self = .hides(try container.decode(String.self, forKey: key))
        }
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CaseKey.self)
        switch self {
        case .screen(let name): try container.encode(name, forKey: CaseKey("screen"))
        case .items(let role, let ids): try container.encode(Items(role: role, ids: ids), forKey: CaseKey("items"))
        case .shows(let id): try container.encode(id, forKey: CaseKey("shows"))
        case .hides(let id): try container.encode(id, forKey: CaseKey("hides"))
        }
    }
}
