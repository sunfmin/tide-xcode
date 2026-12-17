import CryptoKit
import Foundation
import TideConformance
import TideScene
#if os(macOS)
import AppKit
#endif

/// A host: one loaded prototype, any number of sessions on it. The commands
/// are answered alike on every platform; a `Session` draws in the
/// platform's own toolkit, AppKit on the macOS host and UIKit in the iOS
/// host's app (docs/adr/0007-native-host.md). Each session is in a variant
/// of the platform this host draws (ADR 0016).
@MainActor
public final class SceneHost {
    public private(set) var module: LoadedModule
    /// The prototypes linked into the host, shown beside `module`.
    public let linked: [LoadedModule]
    /// The digest of the sources the loaded library was built from.
    public private(set) var revision: String
    var sessions: [String: Session] = [:]
    #if os(macOS)
    public let builder: Builder
    private let scratch: URL
    private var loads = 0
    private var watcher: SourceWatcher?

    /// Builds the prototype and loads it, or loads `built`, the library and
    /// its sources' digest; `scratch` holds the library's copies.
    public init(_ builder: Builder, scratch: URL, built: (library: URL, revision: String)? = nil) throws {
        _ = NSApplication.shared
        NSApp.setActivationPolicy(.prohibited)
        Accessibility.enable()
        AppAccent.use(builder.package)
        self.builder = builder
        self.scratch = scratch
        try FileManager.default.createDirectory(at: scratch, withIntermediateDirectories: true)
        let revision = try built?.revision ?? SceneHost.digest(builder.package)
        let library = try built?.library ?? builder.build().library
        module = try LoadedModule(library, copy: scratch.appendingPathComponent("load-0.dylib"))
        linked = [try SceneHost.conformance()]
        self.revision = revision
    }
    #else
    /// The host of `module`, the library signed into the iOS host's app,
    /// built from the sources whose digest is `revision`. It reloads by
    /// being relaunched (`IOSHost`).
    public init(_ module: LoadedModule, revision: String) throws {
        self.module = module
        linked = [try SceneHost.conformance()]
        self.revision = revision
    }
    #endif

    /// The Moonlight conformance scene, linked into every host.
    private static func conformance() throws -> LoadedModule {
        try LoadedModule(
            describe: ConformanceLibrary.describe, call: ConformanceLibrary.call,
            render: ConformanceLibrary.render, free: ConformanceLibrary.free, from: "the conformance scene"
        )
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

    private func answer(_ command: HostCommand) throws -> HostReply {
        switch command.command {
        case .catalog:
            var reply = HostReply(catalog: SceneHost.shown(module.catalog))
            reply.catalogs = catalogs.map(SceneHost.shown)
            reply.uncovered = SceneHost.uncovered(module.catalog.variants)
            reply.revision = revision
            reply.runtime = .current
            return reply
        case .reload:
            #if os(macOS)
            return HostReply(reload: reload())
            #else
            throw HostError.refused("the iOS host reloads by relaunch: its controller on the Mac (IOSHost) rebuilds, signs and relaunches it")
            #endif
        case .open:
            let id = try need(command.session, "session")
            guard sessions[id] == nil else { throw HostError.refused("session \(id) is open; close it first or pick another name") }
            let scenario = try need(command.scenario, "scenario")
            let module = self.module(showing: scenario)
            let shown = try command.store ?? variant(command.variant, of: module)
            let reply = try module.ask(ModuleRequest(command.finished == true ? .finish : .start, scenario: scenario, locale: shown.locale))
            let session = try Session(id: id, prototype: module.catalog.prototype, scenario: scenario,
                                      variant: shown, reply: reply, whole: command.store != nil)
            if command.finished == true { session.present(Presentation(scroll: module.scroll(of: scenario))) }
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
            try session.take(try module.ask(ModuleRequest(command.finished == true ? .finish : .start, scenario: scenario, locale: session.variant.locale)), scenario: scenario)
            if command.finished == true {
                session.present(Presentation(focus: session.presentation.focus, scroll: module.scroll(of: scenario)))
            }
        case .send:
            try session.take(try module.ask(ModuleRequest(.send, run: session.run, action: try need(command.action, "action"))))
        case .advance:
            try session.take(try module.ask(ModuleRequest(.advance, run: session.run, milliseconds: try need(command.milliseconds, "milliseconds"))))
        case .focus:
            session.present(Presentation(focus: command.target, scroll: session.presentation.scroll))
        case .scroll:
            session.present(Presentation(focus: session.presentation.focus, scroll: command.target))
        case .variant:
            // A project's own variant is given whole, as `open` takes it: an
            // iPhone Duo's session folds to its other display so.
            try session.show(try command.store ?? variant(command.variant, of: module))
        case .capture:
            let path = URL(fileURLWithPath: try need(command.path, "path"))
            let (capture, png) = try session.capture(as: path, revision: revision, scale: command.scale ?? 2)
            var reply = HostReply(session: session.summary, capture: capture)
            #if os(macOS)
            try Session.write(png, to: path)
            #else
            // The iOS host's app is sandboxed: its controller on the Mac
            // (IOSHost) writes the file.
            reply.png = png.base64EncodedString()
            #endif
            return reply
        case .inspect:
            return HostReply(session: session.summary)
        case .controls:
            var reply = HostReply(session: session.summary)
            reply.controls = session.controls()
            reply.observe(session)
            return reply
        case .shot:
            let rect = try command.target.map { try session.element($0, index: command.index ?? 0, module: module).control.rect }
            var reply = HostReply(session: session.summary)
            reply.png = try session.png(rect, scale: command.scale ?? 2).png.base64EncodedString()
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

    /// Gives `session` the input `command` names; answers the controls once
    /// the window has settled after it, what it changed and the actions the
    /// run took.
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
        let after = session.settledControls()
        var reply = HostReply(session: session.summary)
        reply.controls = after
        reply.observe(session)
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

    #if os(macOS)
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
        AppAccent.use(builder.package)
        var outcomes: [ReloadReport.Outcome] = []
        for id in sessionIDs {
            let session = sessions[id]!
            let module = self.module(of: session)
            outcomes.append(module === self.module ? carry(session, session.run) : .init(session: id, kept: true))
            try? session.draw(module, fresh: true)
        }
        return ReloadReport(revision: revision, buildSeconds: built.seconds, loadMs: loadMs, sessions: outcomes)
    }

    /// Reloads whenever a source under the package's `Sources` changes,
    /// telling `changed` what each reload did.
    public func watch(_ changed: @escaping @MainActor (ReloadReport) -> Void) {
        watcher = SourceWatcher(builder.sources) { [weak self] in
            if let self { changed(self.reload()) }
        }
    }

    #endif

    /// Carries `run`, a run an earlier library left, into `session`: kept
    /// where the loaded library's state reads it, else the session restarts
    /// its scenario (or the first, when the scenario is gone) and the
    /// outcome says why.
    private func carry(_ session: Session, _ run: JSONValue) -> ReloadReport.Outcome {
        let adopted = (try? module.ask(ModuleRequest(.adopt, run: run))) ?? ModuleReply(error: "the library did not answer")
        if adopted.error == nil, (try? session.take(adopted)) != nil {
            return .init(session: session.id, kept: true)
        }
        let why = adopted.error ?? "unreadable"
        let scenario = module.catalog.scenarios.contains { $0.id == session.scenario } ? session.scenario : module.catalog.scenarios.first?.id ?? ""
        let restarted = (try? module.ask(ModuleRequest(.start, scenario: scenario, locale: session.variant.locale))) ?? ModuleReply(error: "no scenario")
        try? session.take(restarted, scenario: scenario)
        return .init(session: session.id, kept: false, reset: "\(why); reset to the start of \(scenario)")
    }

    /// Gives the open session `id` the run `run` a previous build of the
    /// library left: how the iOS host's app, relaunched on a rebuild, takes
    /// back each session (`IOSHost.reload`). Drawn after.
    public func restore(_ id: String, run: JSONValue) throws -> ReloadReport.Outcome {
        let session = try open(id)
        let outcome = carry(session, run)
        try session.draw(module(of: session))
        return outcome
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

    /// A digest of the package's `Package.swift` and every file under its
    /// `Sources`, a string catalog or an image as much as Swift: the revision
    /// a capture is bound to, the same for the same sources wherever built.
    /// A file or directory whose name starts with `.` (Finder's, an
    /// editor's) is no source, and a link to a directory is not entered.
    /// tide-xcode computes it too (`source_revision`, service/approval.mbt):
    /// fixtures/revision holds both to one value.
    public static func digest(_ package: URL) throws -> String {
        var hash = SHA256()
        // Each file named relative to the package as listed, never cut from a
        // path the file system resolved: a package reached through a link
        // is the same revision.
        let root = package.appendingPathComponent("Sources").path
        let sources = (FileManager.default.subpaths(atPath: root) ?? [])
            .filter { path in
                var directory: ObjCBool = false
                return !path.split(separator: "/").contains { $0.hasPrefix(".") }
                    && FileManager.default.fileExists(atPath: "\(root)/\(path)", isDirectory: &directory) && !directory.boolValue
            }
            // By UTF-16, as tide-xcode orders them, not by Swift's own order.
            .map { "/Sources/" + $0 }.sorted { $0.utf16.lexicographicallyPrecedes($1.utf16) }
        for name in ["/Package.swift"] + sources {
            hash.update(data: Data(name.utf8))
            hash.update(data: try Data(contentsOf: package.appendingPathComponent(String(name.dropFirst()))))
        }
        return hash.finalize().prefix(6).map { String(format: "%02x", $0) }.joined()
    }
}

#if os(macOS)
/// Calls back on the main queue when a file or directory under `root`
/// changes, once per burst of changes (an editor's save is several); then
/// watches again, from what is under `root` now: a save that replaced a
/// file leaves a watch on a file that is gone.
@MainActor
final class SourceWatcher {
    private let root: URL
    private let changed: @MainActor () -> Void
    private var sources: [DispatchSourceFileSystemObject] = []

    init(_ root: URL, changed: @escaping @MainActor () -> Void) {
        (self.root, self.changed) = (root, changed)
        arm()
    }

    private func arm() {
        let watched = [root] + (FileManager.default.enumerator(at: root, includingPropertiesForKeys: nil)?
            .compactMap { $0 as? URL } ?? [])
        for directory in watched {
            let descriptor = Darwin.open(directory.path, O_EVTONLY)
            guard descriptor >= 0 else { continue }
            let source = DispatchSource.makeFileSystemObjectSource(fileDescriptor: descriptor, eventMask: [.write, .extend, .rename, .delete], queue: .main)
            source.setEventHandler { [weak self] in
                MainActor.assumeIsolated {
                    guard let self, !self.sources.isEmpty else { return }
                    for source in self.sources { source.cancel() }
                    self.sources = []
                    DispatchQueue.main.asyncAfter(deadline: .now() + .milliseconds(20)) { [weak self] in
                        MainActor.assumeIsolated {
                            guard let self else { return }
                            self.changed()
                            self.arm()
                        }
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
#endif

extension HostReply {
    /// What a frame of `session` is, beside its controls: the scene's
    /// bounds, its variant's text size, and what it does not show as the
    /// platform would.
    @MainActor mutating func observe(_ session: Session) {
        bounds = session.bounds
        textSize = session.variant.textSize
        approximations = Canvas.approximations(of: session.variant)
    }
}
