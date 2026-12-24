#if os(macOS)
import Foundation
import TideScene

/// Every scenario's finished frame in every variant this host draws, for
/// review and hand-off: `<out>/<scenario>/<variant>.png`, and
/// `<out>/manifest.json` binding each to its screen, state, variant, host,
/// digest and source revision, and naming the variants left to another host, and the host build that drew them.
/// The variants are the catalog's, or those given in its place (tide-xcode's
/// `evidence` gives the design system's), each drawn as a store screenshot's
/// session is: the whole window the variant's size.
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
        /// Scenarios not drawn whole, each with why: its drawing crashed the
        /// host twice, or as another scenario had, none of its variants
        /// drawn from it on; a session of it the
        /// host did not answer, tried twice; or the host did not launch again.
        public var crashed: [String: String]
    }

    /// Draws them through `host`'s own commands, the ones every host
    /// answers alike: each in a session of its own, opened finished,
    /// captured and closed. With `targets`, the target platforms the
    /// project declares (`iOS`, `iPadOS`, `macOS`), a variant of any other
    /// is neither drawn nor owed: a project without iPadOS gets no iPad
    /// capture. With `scenarios`, only those are drawn, one the prototype
    /// does not declare refused. A session whose drawing crashes the host's
    /// app is drawn once more in the app launched again, unless it crashed as
    /// one before it had: the crash is then the app's, and its scenario costs
    /// only itself, named in `crashed`, the rest drawn. A session the host does not answer, or that another
    /// process ended, is drawn once more in the host launched anew; failing
    /// again, it costs itself alone, its scenario named in `crashed`. A host
    /// that does not launch again keeps what it drew. `log` is told each session's
    /// start and end, each retry, each crash as it comes, and how many are drawn (`Mark`):
    /// tide-xcode keeps it in the run's log.
    @MainActor
    public static func write(_ host: any Hosting, to out: URL, by hostBuild: HostBuild? = nil, variants given: [Variant]? = nil,
                             targets: Set<String>? = nil, scenarios named: [String]? = nil, log: (String) -> Void = Captures.stderr) throws -> Manifest {
        var catalog = host.catalog
        if let named {
            let declared = catalog.scenarios.map(\.id)
            let unknown = named.filter { !declared.contains($0) }
            guard unknown.isEmpty else {
                throw HostError.refused("no scenario \(unknown.map { "`\($0)`" }.joined(separator: ", ")): \(catalog.prototype) declares \(declared.joined(separator: ", "))")
            }
            catalog.scenarios.removeAll { !named.contains($0.id) }
        }
        let listed = host.handle(HostCommand(.catalog))
        let declared = { (device: String) -> Bool in
            guard let targets, let target = Variant.devices[device]?.target else { return true }
            return targets.contains(target)
        }
        let asked = (given ?? catalog.variants).filter { declared($0.platform) }
        let refused: [Uncovered]
        if given != nil {
            refused = asked.compactMap { v in v.refusal(on: host.platform).map { Uncovered(variant: v.id, platform: v.platform, reason: $0) } }
        } else {
            refused = (listed.uncovered ?? []).filter { declared($0.platform) }
        }
        let drawable = asked.filter { $0.refusal(on: host.platform) == nil }
        // A text size the runtime draws as Large would be a capture no
        // larger than the base one: owed by a runtime where text grows.
        let textScales = listed.runtime?.textScales ?? true
        let unscaled = drawable.filter { $0.dynamicTypeSize != .large && !textScales }
        var captures: [Capture] = []
        var crashed: [String: String] = [:]
        // Each variant the library could not read a run of, left out of
        // every scenario from then on.
        var unread: [Uncovered] = []
        let total = catalog.scenarios.count * (drawable.count - unscaled.count)
        log(Mark(.draw, drawn: 0, total: total).line)
        // Each scenario in one run of the host's app, then in the next.
        let runs = runs(of: host, drawing: drawable).map { $0.map { drawable[$0] } }
        // The scenarios that crashed the app, none drawn again, and the crashes.
        var ended: Set<String> = []
        var crashes: [CrashReport] = []
        runs: for (at, run) in runs.enumerated() {
            scenarios: for scenario in catalog.scenarios where !ended.contains(scenario.id) {
                for variant in run where !unscaled.contains(variant) && !unread.contains(where: { $0.variant == variant.id }) {
                    let path = out.appendingPathComponent("\(scenario.id)/\(variant.id).png").path
                    let (named, store): (String?, Variant?) = given == nil ? (variant.id, nil) : (nil, variant)
                    let said = "tide-host: session \(session(scenario.id, named, store)): scenario \(scenario.id), variant \(variant.id), device \(variant.platform)"
                    // A scenario already named is owed whatever comes of it.
                    var retried = crashed[scenario.id] != nil
                    var crashedOnce = false
                    while true {
                        log("\(said): opening")
                        let start = Monotonic.now()
                        do {
                            let taken = try capture(host, scenario.id, variant: named, store: store, to: path)
                            captures.append(taken)
                            log("\(said): captured in \(seconds(since: start)) s\(taken.runtime.map { " on \($0.model)\($0.simulator == true ? " (simulator)" : "")" } ?? "")")
                            log(Mark(.draw, drawn: captures.count, total: total).line)
                            break
                        } catch {
                            log("\(said): failed after \(seconds(since: start)) s: \(error)")
                            if "\(error)".contains(LoadedModule.unreadable) {
                                unread.append(Uncovered(variant: variant.id, platform: variant.platform,
                                                      reason: "variant \(variant.id) is drawn on \(variant.platform), which the project's library could not read a run of: its TideScene predates this host's. Run `tide-xcode upgrade <dir>`, then capture again"))
                                break
                            }
                            guard let why = host.stopped else { throw HostError.refused("\(error). \(finished(captures))") }
                            var again = !retried
                            var fault = "\(error)"
                            if case .ended(let crash) = why {
                                let known = crashedOnce || crashes.contains { $0.frames == crash?.frames }
                                let blame = crash?.blame ?? "the crash is the app's"
                                if known { (again, fault) = (false, "\(fault). It crashed so before: \(blame)") }
                                log(Mark(.draw, crash: "scenario \(scenario.id), variant \(variant.id), \(variant.platform): crashed the \(host.platform.rawValue) host"
                                    + (known ? " again: \(blame); " : again ? ", drawing it once more: " : ": ") + (crash?.summary ?? "\(error)")).line)
                                crashedOnce = true
                                if let crash { crashes.append(crash) }
                            }
                            do { try host.relaunch() } catch let launch {
                                guard !captures.isEmpty else { throw launch }
                                // Those before it lack the runs after this one.
                                let left = at + 1 < runs.count ? catalog.scenarios[...] : catalog.scenarios.drop(while: { $0.id != scenario.id })
                                for left in left where crashed[left.id] == nil {
                                    crashed[left.id] = "\(left.id == scenario.id ? "\(said): \(fault); " : "")not drawn: \(launch)"
                                }
                                break runs
                            }
                            if again {
                                retried = true
                                log("\(said): launched the host again, retrying it once")
                                continue
                            }
                            if case .ended = why {
                                crashed[scenario.id] = fault
                                ended.insert(scenario.id)
                                continue scenarios
                            }
                            if crashed[scenario.id] == nil { crashed[scenario.id] = "\(said): \(error), after retrying it once" }
                            break
                        }
                    }
                }
            }
        }
        // In whichever run each was drawn, a device class's scenario after
        // scenario, its variants as they are listed.
        let places = parted(Array(drawable.indices), by: { drawable[$0].platform }).flatMap { device in
            catalog.scenarios.flatMap { scenario in device.map { "\(scenario.id)/\(drawable[$0].id)" } }
        }
        let place = Dictionary(zip(places, places.indices)) { first, _ in first }
        func at(_ capture: Capture) -> Int { place["\(capture.scenario)/\(capture.variant)"] ?? places.count }
        captures.sort { at($0) < at($1) }
        let manifest = Manifest(prototype: catalog.prototype, revision: host.revision, host: host.platform.rawValue, captures: captures,
                                uncovered: refused + unscaled.map(Captures.unscaled) + unread, failing: failing(catalog, captures), crashed: crashed)
        // No picture made it where every scenario crashed.
        try FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)
        try encoder.encode(Stamped(manifest, by: hostBuild)).write(to: out.appendingPathComponent("manifest.json"))
        return manifest
    }

    /// The places in `variants` of those that each run of `host`'s app
    /// draws: one device class after another, as the iOS host leases one
    /// simulator at a time (docs/adr/0074-simulators-from-simhangar.md), a
    /// Mac's being one, and in each a language the app is started in after
    /// another.
    @MainActor
    static func runs(of host: any Hosting, drawing variants: [Variant]) -> [[Int]] {
        parted(Array(variants.indices), by: { variants[$0].platform }).flatMap { parted($0, by: { host.language(for: variants[$0]) }) }
    }

    /// `places` in parts of one `key` each, in the order each key comes.
    private static func parted<Key: Equatable>(_ places: [Int], by key: (Int) -> Key) -> [[Int]] {
        var parts: [(key: Key, places: [Int])] = []
        for at in places {
            let key = key(at)
            if let part = parts.firstIndex(where: { $0.key == key }) { parts[part].places.append(at) } else { parts.append((key, [at])) }
        }
        return parts.map(\.places)
    }

    /// `scenario`'s finished frame, in `variant` or as the store screenshot
    /// `store`, written to `path` at `scale`: in a session of its own,
    /// opened, captured and closed through `host`'s commands.
    @MainActor
    static func capture(_ host: any Hosting, _ scenario: String, variant: String? = nil, store: Variant? = nil, scale: Int? = nil, to path: String) throws -> Capture {
        let session = session(scenario, variant, store)
        var open = HostCommand(.open, session: session, scenario: scenario, finished: true, variant: variant)
        open.store = store
        var shot = HostCommand(.capture, session: session, path: path)
        shot.scale = scale
        let opened = host.handle(open)
        let taken = opened.error == nil ? host.handle(shot) : opened
        _ = host.handle(HostCommand(.close, session: session))
        guard let capture = taken.capture else { throw HostError.refused(taken.error ?? "\(session) captured nothing") }
        return capture
    }

    /// The session `capture` draws `scenario` in.
    static func session(_ scenario: String, _ variant: String?, _ store: Variant?) -> String {
        "capture-\(scenario)-\(store?.id ?? variant ?? "")"
    }

    /// Seconds since `start`, to a tenth.
    static func seconds(since start: UInt64) -> String {
        String(format: "%.1f", Monotonic.since(start) / 1000)
    }

    /// The captures written before a failure, by scenario: what a run that
    /// stops lost and what it had drawn.
    static func finished(_ captures: [Capture]) -> String {
        var order: [String] = []
        var variants: [String: [String]] = [:]
        for capture in captures {
            if variants[capture.scenario] == nil { order.append(capture.scenario) }
            variants[capture.scenario, default: []].append(capture.variant)
        }
        let each = order.map { "\($0) (\(variants[$0]!.joined(separator: ", ")))" }
        return "\(captures.count) captures finished before it\(each.isEmpty ? "" : ": " + each.joined(separator: "; "))"
    }

    /// Where `write` tells what it draws by default: stderr, which
    /// tide-xcode keeps in the run's log.
    public static func stderr(_ line: String) {
        FileHandle.standardError.write(Data((line + "\n").utf8))
    }

    /// Why `variant` is left to a runtime where text grows.
    static func unscaled(_ variant: Variant) -> Uncovered {
        Uncovered(variant: variant.id, platform: variant.platform,
                  reason: "variant \(variant.id) asks the text size \(variant.textSize), and this runtime draws every text size as Large (measured at launch): a capture would be no larger than the base size's. Capture it where text grows, on a device (docs/adr/0021-captures.md)")
    }

    /// Each scenario whose expectations did not hold, with what was found,
    /// and each whose capture leaves out what its screen presents, or the
    /// item it is scrolled to, or an item its scenario expects shown: a frame
    /// of the presenting screen alone, or of the top, stands for no scenario.
    static func failing(_ catalog: Catalog, _ captures: [Capture]) -> [String: [String]] {
        var failing = Dictionary(uniqueKeysWithValues: catalog.scenarios.filter { !$0.failures.isEmpty }.map { ($0.id, $0.failures) })
        for capture in captures {
            var faults = (capture.undrawn ?? []).map {
                "\(capture.scenario) presents \($0) this host does not draw: its capture shows the screen without it (`tide-xcode help captures`)"
            }
            if let target = capture.presentation.scroll, !capture.elements.contains(where: { $0.id == target }) {
                let mend: String
                if let beyond = capture.beyond, beyond.above > 0 {
                    // It followed, to where the target is laid out (a 2026-12-21 QA trial's plan).
                    mend = "its content did scroll, so place the control by layout (a stack, a grid or a `Layout` of your own), not by `.position` or `.offset`, which move what is drawn and not what a scroll finds"
                } else {
                    // SwiftUI on the Mac scrolls a Form or List to no ID given to
                    // conditional content, where iOS does (a 2026-12-20 QA trial).
                    let mac = capture.host == HostPlatform.macOS.rawValue
                        ? ", and on the Mac give the ID to one view, never to an `if`/`else` or `switch` (nor a `Group` of one), which a Mac `Form` or `List` does not scroll to" : ""
                    mend = "name the control by `.semantic(_:)` and have its `Form` or `List` follow by `.scrolls(_:)`\(mac)"
                }
                faults.append("\(capture.scenario) is scrolled to \(target), which its capture does not show: \(mend) (`tide-xcode help design`)")
            }
            for fault in faults {
                if failing[capture.scenario]?.contains(fault) != true { failing[capture.scenario, default: []].append(fault) }
            }
        }
        for (scenario, ids, cause, variants) in unshown(catalog, captures) {
            failing[scenario, default: []].append(
                "\(scenario) expects \(ids.joined(separator: ", ")) shown, which its capture in \(variants.joined(separator: ", ")) does not show: \(cause.mend(ids))")
        }
        return failing
    }

    /// Why a capture's elements leave out an ID its scenario expects shown.
    enum Unshown: Equatable {
        /// The host read a view of it drawn with a label and no role or
        /// value, an element it leaves out of `elements`.
        case roleless
        /// The host read none of it: the screen was drawn without it.
        case undrawn
        /// The host read none of it in a frame of iOS that leaves out some
        /// of its content: a `Form` or `List` there makes no row far out of
        /// its frame, so it may lie there.
        case unmade
        /// The host does not tell (`Capture.roleless` is none).
        case untold
        /// The screen's title (the ID its semantics gives the role
        /// `title`), on the Mac: drawn as the window's, by no element.
        case windowTitle

        /// What the scenario is told of `ids`.
        func mend(_ ids: [String]) -> String {
            switch self {
            case .roleless: Unshown.roleMend(ids)
            case .undrawn: Captures.unshownMend
            case .unmade: "its content runs past its frame, and an iOS `Form` or `List` makes no row far out of it, so \(ids.count == 1 ? "it" : "each") may lie there: have a scenario of its own scrolled to it (\(ids.map { "`scroll: \"\($0)\"`" }.joined(separator: ", "))) expect it, and this one only what it shows unscrolled; where that scroll finds none, no view carries the ID (`tide-xcode help captures`)"
            case .untold: "if \(ids.count == 1 ? "it is" : "they are") drawn, \(Unshown.roleMend(ids)); if not, \(Captures.unshownMend)"
            case .windowTitle: "the Mac draws the screen's title as its window's title (`navigation-title`), not as an element, so no view carries \(ids.map { "`\($0)`" }.joined(separator: ", ")) there: have the scenario expect it only where a view draws it (`tide-xcode help layout`)"
            }
        }

        static func roleMend(_ ids: [String]) -> String {
            let one = ids.count == 1
            return "\(ids.map { "`\($0)`" }.joined(separator: ", ")) \(one ? "is" : "are") drawn but \(one ? "has" : "have") no role: give \(one ? "it one" : "each one") (`.accessibilityAddTraits(.isImage)` for a drawing, `.isButton`, …, or `.accessibilityRepresentation { Slider(…) }` for a drawn control), as `tide-xcode help captures` says an element with a label and no role is in no evidence"
        }
    }

    /// What a scenario whose capture leaves out what it expects shown is
    /// told, when its screen was drawn without it.
    static let unshownMend = "the screen was drawn without it there, so no review sees it: show it in that variant too (an opened item at compact width in an `.inspector`, presented as a sheet, or a `.sheet` of its own), or have the scenario expect it only where its screen shows it (`tide-xcode help layout`)"

    /// Each scenario's IDs its expectations say are shown (`.shows`) that a
    /// capture's elements leave out, by why (`Unshown`), with the variants
    /// that leave out just those for that why, in the order drawn. A capture
    /// whose screen holds more than its frame (`beyond`) is judged with what
    /// it lays out past the frame (`past`) as shown; one recorded before
    /// captures carried that is not counted. Nor is the scroll target, whose
    /// own fault says more.
    static func unshown(_ catalog: Catalog, _ captures: [Capture]) -> [(scenario: String, ids: [String], cause: Unshown, variants: [String])] {
        var found: [(scenario: String, ids: [String], cause: Unshown, variants: [String])] = []
        for capture in captures where capture.beyond == nil || capture.past != nil {
            guard let entry = catalog.scenarios.first(where: { $0.id == capture.scenario }) else { continue }
            var shown = Set(capture.elements.map(\.id) + (capture.past ?? []))
            var ids: [String] = []
            for case .shows(let id) in entry.expect where id != capture.presentation.scroll && shown.insert(id).inserted { ids.append(id) }
            // On the Mac the screen's title is the window's, which no element carries.
            let titles = capture.host == HostPlatform.macOS.rawValue ? Set(capture.semantics.filter { $0.role == "title" }.map(\.id)) : []
            let titled = ids.filter(titles.contains)
            ids.removeAll(where: titles.contains)
            let unread = capture.beyond != nil && capture.host == HostPlatform.iOS.rawValue ? Unshown.unmade : .undrawn
            let causes: [(Unshown, [String])] = [(.windowTitle, titled)] + (capture.roleless.map { roleless in
                [(.roleless, ids.filter(roleless.contains)), (unread, ids.filter { !roleless.contains($0) })]
            } ?? [(.untold, ids)])
            for (cause, ids) in causes where !ids.isEmpty {
                if let at = found.firstIndex(where: { $0.scenario == capture.scenario && $0.ids == ids && $0.cause == cause }) {
                    if !found[at].variants.contains(capture.variant) { found[at].variants.append(capture.variant) }
                } else {
                    found.append((capture.scenario, ids, cause, [capture.variant]))
                }
            }
        }
        return found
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

    /// Draws them through `host`'s own commands, each in a store
    /// screenshot's session of its own, closed after.
    @MainActor
    public static func take(_ host: any Hosting, _ plan: Plan) throws -> Taken {
        let catalog = host.catalog
        let declared = catalog.scenarios.map(\.id)
        var unknown: [String] = []
        for shot in plan.shots where !declared.contains(shot.scenario) && !unknown.contains(shot.scenario) {
            unknown.append(shot.scenario)
        }
        var captures: [Int: Capture] = [:]
        let uncovered = unknown.isEmpty ? plan.shots.compactMap { shot in shot.variant.refusal(on: host.platform).map { Refused(path: shot.path, reason: $0) } } : []
        if unknown.isEmpty {
            for at in Captures.runs(of: host, drawing: plan.shots.map(\.variant)).joined() {
                let shot = plan.shots[at]
                if shot.variant.refusal(on: host.platform) != nil { continue }
                captures[at] = try Captures.capture(host, shot.scenario, store: shot.variant, scale: shot.scale, to: shot.path)
            }
        }
        let taken = plan.shots.indices.compactMap { captures[$0] }
        return Taken(prototype: catalog.prototype, revision: host.revision, unknown: unknown, declared: declared,
                     captures: taken, uncovered: uncovered, failing: Captures.failing(catalog, taken))
    }
}
#endif
