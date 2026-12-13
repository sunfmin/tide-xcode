import Foundation
import SwiftUI

/// A prototype: production SwiftUI screens driven by typed state and typed
/// actions, with replaceable dependencies (GLOSSARY.md). Everything a host,
/// a preview or a test needs to run it is declared here, once, in Swift.
public protocol Prototype {
    /// The whole app's state, navigation included: what a session holds and
    /// what a reload tries to carry over (`Run.adopt`).
    associatedtype State: Codable & Equatable
    /// Everything a screen can ask for.
    associatedtype Action: Codable & Equatable
    /// The deterministic dependencies' data: what a fixture answers, in
    /// order. A live dependency replaces it without touching the views.
    associatedtype Fixtures: Codable & Equatable
    associatedtype Root: View

    /// The prototype's name, as the catalog and captures write it.
    static var name: String { get }
    /// Every scenario, each a repeatable start, actions and expectations.
    static var scenarios: [Scenario<Self>] { get }
    /// The variants it is shown and captured in: `Variant.standard` unless
    /// it names its own.
    static var variants: [Variant] { get }
    /// The screen `state` shows.
    static func screen(of state: State) -> String
    /// The semantic items `state` shows, each with its stable ID: what a
    /// test, a replay or a reviewer names, never a pixel position.
    static func semantics(of state: State) -> [SemanticItem]
    /// Applies `action`. Time, IDs and the fixtures' answers come from
    /// `world`; later work is scheduled on it (`World.schedule`).
    static func reduce(_ state: inout State, _ action: Action, _ world: inout World<Action, Fixtures>)
    /// The production view of `state`; it reports what the user asks for
    /// through `send`.
    @MainActor static func view(_ state: State, send: @escaping (Action) -> Void) -> Root
}

/// One item a screen shows, as tests and review name it.
public struct SemanticItem: Codable, Equatable, Hashable, Sendable {
    /// Stable across renders, reloads and runs: derived from the item's
    /// model identity, never from its position.
    public var id: String
    /// What it is: `row`, `button`, `field`, `banner`, `title`…
    public var role: String
    public var label: String

    public init(_ id: String, role: String, label: String) {
        self.id = id
        self.role = role
        self.label = label
    }
}
