#if os(macOS)
import Foundation
import TideScene

/// Every scenario's finished frame in every variant this host draws, for
/// review and hand-off: `<out>/<scenario>/<variant>.png`, and
/// `<out>/manifest.json` binding each to its screen, state, variant, host,
/// digest and source revision, and naming the variants left to another host.
public enum Captures {
    public struct Manifest: Codable {
        public var prototype: String
        public var revision: String
        /// The host that drew every capture.
        public var host: String
        public var captures: [Capture]
        /// The variants another host owes, none drawn: missing coverage.
        public var uncovered: [Uncovered]
        /// Scenarios whose expectations did not hold, with what was found.
        public var failing: [String: [String]]
    }

    @MainActor
    public static func write(_ host: SceneHost, to out: URL) throws -> Manifest {
        let catalog = host.module.catalog
        var captures: [Capture] = []
        for scenario in catalog.scenarios {
            for variant in catalog.variants where variant.refusal(on: Session.host) == nil {
                let path = out.appendingPathComponent("\(scenario.id)/\(variant.id).png")
                captures.append(try host.capture(scenario.id, in: variant, to: path))
            }
        }
        let manifest = Manifest(prototype: catalog.prototype, revision: host.revision, host: Session.host.rawValue, captures: captures,
                                uncovered: SceneHost.uncovered(catalog.variants), failing: failing(catalog))
        try encoder.encode(manifest).write(to: out.appendingPathComponent("manifest.json"))
        return manifest
    }

    static func failing(_ catalog: Catalog) -> [String: [String]] {
        Dictionary(uniqueKeysWithValues: catalog.scenarios.filter { !$0.failures.isEmpty }.map { ($0.id, $0.failures) })
    }

    static var encoder: JSONEncoder {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        return encoder
    }
}

/// Store screenshots: each shot a plan names, one scenario's finished frame
/// in a variant of its own at a scale of its own, opaque, as App Store
/// Connect takes it. Which displays, sizes and locales is the plan's to say
/// (tide-xcode's `release screenshots` writes it); the host only draws.
public enum Screenshots {
    public struct Shot: Codable, Equatable {
        public var path: String
        public var scenario: String
        public var variant: Variant
        public var scale: Int

        public init(path: String, scenario: String, variant: Variant, scale: Int) {
            self.path = path
            self.scenario = scenario
            self.variant = variant
            self.scale = scale
        }
    }

    public struct Plan: Codable, Equatable {
        public var shots: [Shot]

        public init(shots: [Shot]) { self.shots = shots }
    }

    public struct Taken: Codable, Equatable {
        public var prototype: String
        public var revision: String
        /// The scenarios the plan names that the prototype does not declare:
        /// when any is, nothing is drawn.
        public var unknown: [String]
        /// Every scenario the prototype declares.
        public var declared: [String]
        public var captures: [Capture]
        /// The shots this host does not draw, none written, each with why.
        public var uncovered: [Refused]
        /// Scenarios whose expectations did not hold, with what was found.
        public var failing: [String: [String]]
    }

    public struct Refused: Codable, Equatable {
        public var path: String
        public var reason: String
    }

    @MainActor
    public static func take(_ host: SceneHost, _ plan: Plan) throws -> Taken {
        let catalog = host.module.catalog
        let declared = catalog.scenarios.map(\.id)
        var unknown: [String] = []
        for shot in plan.shots where !declared.contains(shot.scenario) && !unknown.contains(shot.scenario) {
            unknown.append(shot.scenario)
        }
        var captures: [Capture] = []
        var uncovered: [Refused] = []
        if unknown.isEmpty {
            for shot in plan.shots {
                if let why = shot.variant.refusal(on: Session.host) {
                    uncovered.append(Refused(path: shot.path, reason: why))
                    continue
                }
                captures.append(try host.capture(shot.scenario, in: shot.variant, scale: shot.scale, store: true, to: URL(fileURLWithPath: shot.path)))
            }
        }
        return Taken(prototype: catalog.prototype, revision: host.revision, unknown: unknown, declared: declared,
                     captures: captures, uncovered: uncovered, failing: Captures.failing(catalog))
    }
}
#endif
