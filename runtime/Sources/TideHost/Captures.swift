import Foundation
import TideScene

/// Every scenario's finished frame in every variant, for review and
/// hand-off: `<out>/<scenario>/<variant>.png`, and `<out>/manifest.json`
/// binding each to its screen, state, variant, digest and source revision.
public enum Captures {
    public struct Manifest: Codable {
        public var prototype: String
        public var revision: String
        public var captures: [Capture]
        /// Scenarios whose expectations did not hold, with what was found.
        public var failing: [String: [String]]
    }

    @MainActor
    public static func write(_ host: SceneHost, to out: URL) throws -> Manifest {
        let catalog = host.module.catalog
        var captures: [Capture] = []
        for scenario in catalog.scenarios {
            for variant in catalog.variants {
                let session = "capture-\(scenario.id)-\(variant.id)"
                let opened = host.handle(HostCommand(.open, session: session, scenario: scenario.id, finished: true, variant: variant.id))
                if let error = opened.error { throw HostError.refused(error) }
                let path = out.appendingPathComponent("\(scenario.id)/\(variant.id).png").path
                let captured = host.handle(HostCommand(.capture, session: session, path: path))
                _ = host.handle(HostCommand(.close, session: session))
                guard let capture = captured.capture else { throw HostError.refused(captured.error ?? "no capture") }
                captures.append(capture)
            }
        }
        let failing = Dictionary(uniqueKeysWithValues: catalog.scenarios.filter { !$0.failures.isEmpty }.map { ($0.id, $0.failures) })
        let manifest = Manifest(prototype: catalog.prototype, revision: host.revision, captures: captures, failing: failing)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        try encoder.encode(manifest).write(to: out.appendingPathComponent("manifest.json"))
        return manifest
    }
}
