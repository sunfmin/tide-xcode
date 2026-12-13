#if os(macOS)
import Foundation
import TideScene

/// Every scenario replayed through the host, each as what it means rather
/// than how it looks: its expectations and what they found, the screens it
/// starts and ends on, the run it reaches and the elements shown there.
/// Two replays of the same sources are equal; what differs between a
/// replay before a change and one after is what the change did to the
/// scenarios' semantics. Pixels play no part.
public enum Replay {
    public struct Record: Codable, Equatable {
        public var prototype: String
        public var revision: String
        /// The host that replayed it: what a reader checks it asked for.
        public var host: String
        public var scenarios: [Scenario]
    }

    public struct Scenario: Codable, Equatable {
        public var id: String
        public var title: String
        public var screen: String
        public var ends: String
        public var expect: [Expectation]
        /// What the expectations found, empty when every one holds.
        public var failures: [String]
        /// The run after the steps: its state and its world.
        public var run: JSONValue
        /// The elements shown once the steps are taken.
        public var elements: [SemanticItem]
    }

    /// Opens each scenario finished in a session of its own, drawn, and
    /// reads what it reached.
    @MainActor
    public static func run(_ host: any Hosting) throws -> Record {
        let catalog = host.catalog
        var scenarios: [Scenario] = []
        for entry in catalog.scenarios {
            let session = "replay-\(entry.id)"
            let opened = host.handle(HostCommand(.open, session: session, scenario: entry.id, finished: true))
            _ = host.handle(HostCommand(.close, session: session))
            guard let summary = opened.session else { throw HostError.refused(opened.error ?? "\(entry.id) did not open") }
            scenarios.append(Scenario(
                id: entry.id, title: entry.title, screen: entry.screen, ends: summary.screen,
                expect: entry.expect, failures: entry.failures, run: summary.run, elements: summary.semantics
            ))
        }
        return Record(prototype: catalog.prototype, revision: host.revision, host: host.platform.rawValue, scenarios: scenarios)
    }
}
#endif
