import AppKit
import CryptoKit
import Foundation
import TideConformance
import TideScene

/// What a client asks the host: one JSON object per line on `tide-host
/// serve`'s stdin, `{"command": "open", "session": "a", "scenario": "…"}`.
public struct HostCommand: Codable, Equatable {
    public enum Name: String, Codable, CaseIterable {
        /// Opens `session` on `scenario` (its start), in `variant`.
        case open
        /// Switches `session` to `scenario`: another state, or another
        /// screen. `finished` takes its steps first.
        case scenario
        /// Sends `action`, a typed action as JSON, to `session`.
        case send
        /// Moves `session`'s clock on by `milliseconds`.
        case advance
        /// Focuses the field `target` (none: nothing).
        case focus
        /// Scrolls to the item `target` (none: the top).
        case scroll
        /// Shows `session` in `variant`.
        case variant
        /// Writes `session`'s frame to `path` as a PNG.
        case capture
        /// Answers `session` as it is.
        case inspect
        /// Rebuilds and reloads the library, carrying each session's run
        /// over where the new state reads it.
        case reload
        /// Closes `session` and its window.
        case close
        /// Answers the catalog: scenarios and variants.
        case catalog
        /// Answers `session`'s controls as its views draw them.
        case controls
        /// Presses the `index`th control carrying the semantic ID `target`:
        /// its view's own action runs. A field takes focus.
        case press
        /// Types `text` into the field `target` (`index`), after what it
        /// holds.
        case type
        /// Empties the field `target` (`index`).
        case clear
        /// Scrolls what is under the scene point `x, y` by `dx, dy`.
        case wheel
        /// Answers `session`'s frame as a PNG, in the reply, with the
        /// session it shows: of the control `target` (`index`), when given.
        case shot
    }

    /// Echoed in the reply, so a client tells it from the lines the host
    /// writes unasked (a reload on a saved source).
    public var id: Int?
    public var command: Name
    public var session: String?
    public var scenario: String?
    public var finished: Bool?
    public var variant: String?
    public var action: JSONValue?
    public var milliseconds: Int?
    public var target: String?
    public var path: String?
    public var index: Int?
    public var text: String?
    public var x: Double?
    public var y: Double?
    public var dx: Double?
    public var dy: Double?

    public init(
        _ command: Name, session: String? = nil, scenario: String? = nil, finished: Bool? = nil,
        variant: String? = nil, action: JSONValue? = nil, milliseconds: Int? = nil,
        target: String? = nil, path: String? = nil, index: Int? = nil, text: String? = nil
    ) {
        self.command = command
        self.session = session
        self.scenario = scenario
        self.finished = finished
        self.variant = variant
        self.action = action
        self.milliseconds = milliseconds
        self.target = target
        self.path = path
        self.index = index
        self.text = text
    }
}

/// The host's answer to one command, and how long it took to the frame.
public struct HostReply: Codable, Equatable {
    /// The command's `id`.
    public var id: Int?
    public var error: String?
    /// Why an input was refused, when it was.
    public var refusal: InputRefusal?
    public var session: SessionSummary?
    public var capture: Capture?
    public var reload: ReloadReport?
    public var catalog: Catalog?
    /// Every prototype the host shows: the one it loaded, then those linked
    /// in (the Moonlight conformance scene).
    public var catalogs: [Catalog]?
    /// `catalog`'s answer: the digest of the sources the loaded library was
    /// built from, as a reload reports it.
    public var revision: String?
    /// The session's controls after the command.
    public var controls: [Control]?
    /// The semantic IDs whose label, value or traits the input changed, or
    /// that it showed or hid: its observable outcome.
    public var changed: [String]?
    /// The actions the views sent and the run took, encoded from the
    /// prototype's typed actions.
    public var actions: [JSONValue]?
    /// `catalog`'s answer: the loaded prototype's variants this host does
    /// not draw, each with why. The catalogs answered leave them out.
    public var uncovered: [Uncovered]?
    /// `shot`'s PNG, base64.
    public var png: String?
    /// Milliseconds from reading the command to the frame drawn or the file
    /// written.
    public var ms: Double = 0

    public init(error: String? = nil, session: SessionSummary? = nil, capture: Capture? = nil, reload: ReloadReport? = nil, catalog: Catalog? = nil) {
        self.error = error
        self.session = session
        self.capture = capture
        self.reload = reload
        self.catalog = catalog
    }
}

/// A variant a host does not draw, and why: coverage another host owes.
public struct Uncovered: Codable, Equatable {
    public var variant: String
    public var platform: String
    public var reason: String
}

/// What a reload did: the build, the load, and each session kept or reset.
public struct ReloadReport: Codable, Equatable {
    public var revision: String
    public var buildSeconds: Double
    public var loadMs: Double
    public var sessions: [Outcome]
    public var error: String?

    public struct Outcome: Codable, Equatable {
        public var session: String
        /// True when the run carried over as it was.
        public var kept: Bool
        /// Why the run was reset to its scenario's start, when it was.
        public var reset: String?
    }
}

/// The macOS host: one loaded prototype, any number of sessions on it, each
/// in a Mac variant (ADR 0002).
@MainActor
public final class SceneHost {
    public let builder: Builder
    public private(set) var module: LoadedModule
    /// The prototypes linked into the host, shown beside `module`.
    public let linked: [LoadedModule]
    /// The digest of the sources the loaded library was built from.
    public private(set) var revision: String
    var sessions: [String: Session] = [:]
    private let scratch: URL
    private var loads = 0
    private var watcher: SourceWatcher?

    /// Builds the prototype and loads it; `scratch` holds the library's
    /// copies.
    public init(_ builder: Builder, scratch: URL) throws {
        _ = NSApplication.shared
        NSApp.setActivationPolicy(.prohibited)
        Accessibility.enable()
        self.builder = builder
        self.scratch = scratch
        try FileManager.default.createDirectory(at: scratch, withIntermediateDirectories: true)
        let revision = try SceneHost.digest(builder.package)
        let (library, _) = try builder.build()
        module = try LoadedModule(library, copy: scratch.appendingPathComponent("load-0.dylib"))
        linked = [try LoadedModule(
            describe: ConformanceLibrary.describe, call: ConformanceLibrary.call,
            render: ConformanceLibrary.render, free: ConformanceLibrary.free, from: "the conformance scene"
        )]
        self.revision = revision
    }

    /// Every prototype shown: the loaded one first.
    public var catalogs: [Catalog] { ([module] + linked).map(\.catalog) }

    public var sessionIDs: [String] { sessions.keys.sorted() }

    /// Answers `command`; a refusal is a reply with `error`, never a throw.
    public func handle(_ command: HostCommand) -> HostReply {
        let start = Monotonic.now()
        var reply: HostReply
        do {
            reply = try answer(command)
        } catch let error as InputError {
            reply = HostReply(error: error.description)
            reply.refusal = error.refusal
        } catch {
            reply = HostReply(error: "\(error)")
        }
        reply.ms = Monotonic.since(start)
        reply.id = command.id
        return reply
    }

    /// `scenario`'s finished frame in `variant`, which the catalog need not
    /// declare, written to `path` at `scale`: in a session of its own,
    /// closed after. A `store` one is a screenshot as App Store Connect takes
    /// it: the whole window the variant's size, opaque.
    public func capture(_ scenario: String, in variant: Variant, scale: Int = 2, store: Bool = false, to path: URL) throws -> Capture {
        let id = "capture-\(scenario)-\(variant.id)"
        guard sessions[id] == nil else { throw HostError.refused("session \(id) is open; close it first") }
        let session = try Session(id: id, prototype: module.catalog.prototype, scenario: scenario, variant: variant, reply: try module.ask(ModuleRequest(.finish, scenario: scenario)), whole: store)
        defer { session.close() }
        try session.draw(module)
        return try session.capture(to: path, revision: revision, scale: scale, opaque: store)
    }

    private func answer(_ command: HostCommand) throws -> HostReply {
        switch command.command {
        case .catalog:
            var reply = HostReply(catalog: SceneHost.shown(module.catalog))
            reply.catalogs = catalogs.map(SceneHost.shown)
            reply.uncovered = SceneHost.uncovered(module.catalog.variants)
            reply.revision = revision
            return reply
        case .reload:
            return HostReply(reload: reload())
        case .open:
            let id = try need(command.session, "session")
            guard sessions[id] == nil else { throw HostError.refused("session \(id) is open; close it first or pick another name") }
            let scenario = try need(command.scenario, "scenario")
            let module = self.module(showing: scenario)
            let reply = try module.ask(ModuleRequest(command.finished == true ? .finish : .start, scenario: scenario))
            let session = try Session(id: id, prototype: module.catalog.prototype, scenario: scenario,
                                      variant: try variant(command.variant, of: module), reply: reply)
            try session.draw(module)
            sessions[id] = session
            return HostReply(session: session.summary)
        default:
            break
        }
        let session = try open(command.session)
        let module = self.module(of: session)
        switch command.command {
        case .scenario:
            let scenario = try need(command.scenario, "scenario")
            guard self.module(showing: scenario) === module else {
                throw HostError.refused("\(scenario) is not a scenario of \(session.prototype): open a session on it")
            }
            try session.take(try module.ask(ModuleRequest(command.finished == true ? .finish : .start, scenario: scenario)), scenario: scenario)
        case .send:
            try session.take(try module.ask(ModuleRequest(.send, run: session.run, action: try need(command.action, "action"))))
        case .advance:
            try session.take(try module.ask(ModuleRequest(.advance, run: session.run, milliseconds: try need(command.milliseconds, "milliseconds"))))
        case .focus:
            session.present(Presentation(focus: command.target, scroll: session.presentation.scroll))
        case .scroll:
            session.present(Presentation(focus: session.presentation.focus, scroll: command.target))
        case .variant:
            try session.show(try variant(command.variant, of: module))
        case .capture:
            let capture = try session.capture(to: URL(fileURLWithPath: try need(command.path, "path")), revision: revision)
            return HostReply(session: session.summary, capture: capture)
        case .inspect:
            return HostReply(session: session.summary)
        case .controls:
            var reply = HostReply(session: session.summary)
            reply.controls = session.controls()
            return reply
        case .shot:
            let rect = try command.target.map { try session.element($0, index: command.index ?? 0, module: module).control.rect }
            var reply = HostReply(session: session.summary)
            reply.png = try session.png(rect).png.base64EncodedString()
            return reply
        case .press, .type, .clear, .wheel:
            return try input(command, session, module)
        case .close:
            session.close()
            sessions[session.id] = nil
            return HostReply(session: session.summary)
        case .open, .reload, .catalog:
            break
        }
        try session.draw(module)
        return HostReply(session: session.summary)
    }

    /// Gives `session` the input `command` names; answers the controls after
    /// it, what it changed and the actions the run took.
    private func input(_ command: HostCommand, _ session: Session, _ module: LoadedModule) throws -> HostReply {
        let before = session.controls()
        let index = command.index ?? 0
        var actions: [JSONValue] = []
        switch command.command {
        case .press:
            actions = try session.press(try need(command.target, "target"), index: index, module: module)
        case .type:
            actions = try session.type(try need(command.target, "target"), index: index, text: try need(command.text, "text"), replace: false, module: module)
        case .clear:
            actions = try session.type(try need(command.target, "target"), index: index, text: "", replace: true, module: module)
        default:
            try session.wheel(x: try need(command.x, "x"), y: try need(command.y, "y"), dx: command.dx ?? 0, dy: command.dy ?? 0, module: module)
        }
        let after = session.controls()
        var reply = HostReply(session: session.summary)
        reply.controls = after
        // A field typed into changed, whether or not its text may be shown.
        let typed = command.command == .type || command.command == .clear ? command.target.map { [$0] } ?? [] : []
        reply.changed = Array(Set(SceneHost.changed(before, after) + typed)).sorted()
        reply.actions = actions
        return reply
    }

    /// The semantic IDs whose label, value or traits differ between two
    /// readings, or that only one shows. Focus is not a change of the
    /// control: the reply's session names it.
    static func changed(_ before: [Control], _ after: [Control]) -> [String] {
        func seen(_ controls: [Control]) -> [String: [String]] {
            Dictionary(grouping: controls, by: \.id).mapValues { group in
                group.map { "\($0.label)|\($0.value ?? "")|\($0.traits.filter { $0 != "focused" }.sorted())" }
            }
        }
        let (old, new) = (seen(before), seen(after))
        return Set(old.keys).union(new.keys).filter { old[$0] != new[$0] }.sorted()
    }

    /// Rebuilds and loads the library, then carries every session over:
    /// its run kept where the new state reads it, else reset to its
    /// scenario's start with the reason. A failed build or load changes
    /// nothing and says why.
    public func reload() -> ReloadReport {
        let revision = (try? SceneHost.digest(builder.package)) ?? "unknown"
        let built: (library: URL, seconds: Double)
        do {
            built = try builder.build()
        } catch {
            return ReloadReport(revision: self.revision, buildSeconds: 0, loadMs: 0, sessions: [], error: "\(error)")
        }
        let start = Monotonic.now()
        loads += 1
        do {
            module = try LoadedModule(built.library, copy: scratch.appendingPathComponent("load-\(loads).dylib"))
        } catch {
            return ReloadReport(revision: self.revision, buildSeconds: built.seconds, loadMs: Monotonic.since(start), sessions: [], error: "\(error)")
        }
        let loadMs = Monotonic.since(start)
        self.revision = revision
        var outcomes: [ReloadReport.Outcome] = []
        for id in sessionIDs {
            let session = sessions[id]!
            let module = self.module(of: session)
            outcomes.append(module === self.module ? carry(session) : .init(session: id, kept: true))
            try? session.draw(module, fresh: true)
        }
        return ReloadReport(revision: revision, buildSeconds: built.seconds, loadMs: loadMs, sessions: outcomes)
    }

    private func carry(_ session: Session) -> ReloadReport.Outcome {
        let adopted = (try? module.ask(ModuleRequest(.adopt, run: session.run))) ?? ModuleReply(error: "the library did not answer")
        if adopted.error == nil, (try? session.take(adopted)) != nil {
            return .init(session: session.id, kept: true)
        }
        let why = adopted.error ?? "unreadable"
        let scenario = module.catalog.scenarios.contains { $0.id == session.scenario } ? session.scenario : module.catalog.scenarios.first?.id ?? ""
        let restarted = (try? module.ask(ModuleRequest(.start, scenario: scenario))) ?? ModuleReply(error: "no scenario")
        try? session.take(restarted, scenario: scenario)
        return .init(session: session.id, kept: false, reset: "\(why); reset to the start of \(scenario)")
    }

    /// Reloads whenever a source under the package's `Sources` changes,
    /// telling `changed` what each reload did.
    public func watch(_ changed: @escaping @MainActor (ReloadReport) -> Void) {
        // Watched again after each reload: a save that replaced a file
        // leaves the old watch on a file that is gone.
        watcher = SourceWatcher(builder.sources) { [weak self] in
            guard let self else { return }
            let report = self.reload()
            self.watch(changed)
            changed(report)
        }
    }

    private func open(_ id: String?) throws -> Session {
        let id = try need(id, "session")
        guard let session = sessions[id] else {
            throw HostError.refused("no session \(id); open ones are \(sessionIDs.joined(separator: ", "))")
        }
        return session
    }

    /// The module that shows `scenario`: a linked one that has it, else the
    /// loaded one, which refuses it if it has it not.
    private func module(showing scenario: String) -> LoadedModule {
        linked.first { $0.catalog.scenarios.contains { $0.id == scenario } } ?? module
    }

    private func module(of session: Session) -> LoadedModule {
        linked.first { $0.catalog.prototype == session.prototype } ?? module
    }

    /// The variant `id` of `module`, refused unless this host draws it;
    /// none: the first it draws.
    private func variant(_ id: String?, of module: LoadedModule) throws -> Variant {
        let variants = module.catalog.variants
        guard let id else {
            guard let first = variants.first(where: { $0.refusal(on: Session.host) == nil }) else {
                throw HostError.refused("\(module.catalog.prototype) declares no variant the \(Session.host.rawValue) host draws: \(SceneHost.uncovered(variants).map(\.reason).joined(separator: "; "))")
            }
            return first
        }
        guard let found = variants.first(where: { $0.id == id }) else {
            throw HostError.refused("no variant \(id); variants are \(variants.map(\.id).joined(separator: ", "))")
        }
        try Session.admit(found)
        return found
    }

    /// The variants of `variants` this host does not draw, each with why:
    /// coverage another host owes, reported and never drawn here.
    static func uncovered(_ variants: [Variant]) -> [Uncovered] {
        variants.compactMap { v in v.refusal(on: Session.host).map { Uncovered(variant: v.id, platform: v.platform, reason: $0) } }
    }

    /// `catalog` as this host shows it: the variants it draws alone.
    static func shown(_ catalog: Catalog) -> Catalog {
        var shown = catalog
        shown.variants = catalog.variants.filter { $0.refusal(on: Session.host) == nil }
        return shown
    }

    private func need<T>(_ value: T?, _ name: String) throws -> T {
        guard let value else { throw HostError.refused("this command takes `\(name)`") }
        return value
    }

    /// A digest of the package's manifest and sources: the revision a
    /// capture is bound to, the same for the same sources wherever built.
    public static func digest(_ package: URL) throws -> String {
        var hash = SHA256()
        let files = (FileManager.default.enumerator(at: package.appendingPathComponent("Sources"), includingPropertiesForKeys: nil)?
            .compactMap { $0 as? URL }.filter { $0.pathExtension == "swift" } ?? [])
            .map { $0.standardizedFileURL.path }.sorted()
        for path in [package.appendingPathComponent("Package.swift").path] + files {
            hash.update(data: Data(path.dropFirst(package.path.count).utf8))
            hash.update(data: try Data(contentsOf: URL(fileURLWithPath: path)))
        }
        return hash.finalize().prefix(6).map { String(format: "%02x", $0) }.joined()
    }
}

/// Calls back on the main queue once a file or directory under `root`
/// changes, once per burst of changes (an editor's save is several), then
/// no more.
@MainActor
final class SourceWatcher {
    private var sources: [DispatchSourceFileSystemObject] = []
    private var pending = false

    init(_ root: URL, changed: @escaping @MainActor () -> Void) {
        let watched = [root] + (FileManager.default.enumerator(at: root, includingPropertiesForKeys: nil)?
            .compactMap { $0 as? URL } ?? [])
        for directory in watched {
            let descriptor = Darwin.open(directory.path, O_EVTONLY)
            guard descriptor >= 0 else { continue }
            let source = DispatchSource.makeFileSystemObjectSource(fileDescriptor: descriptor, eventMask: [.write, .extend, .rename, .delete], queue: .main)
            source.setEventHandler { [weak self] in
                MainActor.assumeIsolated {
                    guard let self, !self.pending else { return }
                    self.pending = true
                    for source in self.sources { source.cancel() }
                    DispatchQueue.main.asyncAfter(deadline: .now() + .milliseconds(20)) {
                        MainActor.assumeIsolated { changed() }
                    }
                }
            }
            source.setCancelHandler { Darwin.close(descriptor) }
            source.resume()
            sources.append(source)
        }
    }

    deinit {
        for source in sources { source.cancel() }
    }
}
