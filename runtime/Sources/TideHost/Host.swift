import AppKit
import CryptoKit
import Foundation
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
    }

    public var command: Name
    public var session: String?
    public var scenario: String?
    public var finished: Bool?
    public var variant: String?
    public var action: JSONValue?
    public var milliseconds: Int?
    public var target: String?
    public var path: String?

    public init(
        _ command: Name, session: String? = nil, scenario: String? = nil, finished: Bool? = nil,
        variant: String? = nil, action: JSONValue? = nil, milliseconds: Int? = nil,
        target: String? = nil, path: String? = nil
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
    }
}

/// The host's answer to one command, and how long it took to the frame.
public struct HostReply: Codable, Equatable {
    public var error: String?
    public var session: SessionSummary?
    public var capture: Capture?
    public var reload: ReloadReport?
    public var catalog: Catalog?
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

/// The macOS host: one loaded prototype, any number of sessions on it.
@MainActor
public final class SceneHost {
    public let builder: Builder
    public private(set) var module: LoadedModule
    /// The digest of the sources the loaded library was built from.
    public private(set) var revision: String
    private var sessions: [String: Session] = [:]
    private let scratch: URL
    private var loads = 0
    private var watcher: SourceWatcher?

    /// Builds the prototype and loads it; `scratch` holds the library's
    /// copies.
    public init(_ builder: Builder, scratch: URL) throws {
        _ = NSApplication.shared
        NSApp.setActivationPolicy(.prohibited)
        self.builder = builder
        self.scratch = scratch
        try FileManager.default.createDirectory(at: scratch, withIntermediateDirectories: true)
        let revision = try SceneHost.digest(builder.package)
        let (library, _) = try builder.build()
        module = try LoadedModule(library, copy: scratch.appendingPathComponent("load-0.dylib"))
        self.revision = revision
    }

    public var sessionIDs: [String] { sessions.keys.sorted() }

    /// Answers `command`; a refusal is a reply with `error`, never a throw.
    public func handle(_ command: HostCommand) -> HostReply {
        let start = Monotonic.now()
        var reply: HostReply
        do {
            reply = try answer(command)
        } catch {
            reply = HostReply(error: "\(error)")
        }
        reply.ms = Monotonic.since(start)
        return reply
    }

    /// `scenario`'s finished frame in `variant`, which the catalog need not
    /// declare, written to `path` at `scale`: in a session of its own,
    /// closed after. A `store` one is a screenshot as App Store Connect takes
    /// it: the whole window the variant's size, opaque.
    public func capture(_ scenario: String, in variant: Variant, scale: Int = 2, store: Bool = false, to path: URL) throws -> Capture {
        let id = "capture-\(scenario)-\(variant.id)"
        guard sessions[id] == nil else { throw HostError.refused("session \(id) is open; close it first") }
        let session = try Session(id: id, scenario: scenario, variant: variant, reply: try module.ask(ModuleRequest(.finish, scenario: scenario)), whole: store)
        defer { session.close() }
        try session.draw(module)
        return try session.capture(to: path, revision: revision, scale: scale, opaque: store)
    }

    private func answer(_ command: HostCommand) throws -> HostReply {
        switch command.command {
        case .catalog:
            return HostReply(catalog: module.catalog)
        case .reload:
            return HostReply(reload: reload())
        case .open:
            let id = try need(command.session, "session")
            guard sessions[id] == nil else { throw HostError.refused("session \(id) is open; close it first or pick another name") }
            let scenario = try need(command.scenario, "scenario")
            let reply = try module.ask(ModuleRequest(command.finished == true ? .finish : .start, scenario: scenario))
            let session = try Session(id: id, scenario: scenario, variant: try variant(command.variant), reply: reply)
            try session.draw(module)
            sessions[id] = session
            return HostReply(session: session.summary)
        default:
            break
        }
        let session = try open(command.session)
        switch command.command {
        case .scenario:
            let scenario = try need(command.scenario, "scenario")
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
            session.show(try variant(command.variant))
        case .capture:
            let capture = try session.capture(to: URL(fileURLWithPath: try need(command.path, "path")), revision: revision)
            return HostReply(session: session.summary, capture: capture)
        case .inspect:
            return HostReply(session: session.summary)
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
            outcomes.append(carry(session))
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

    private func variant(_ id: String?) throws -> Variant {
        let variants = module.catalog.variants
        guard let id else { return variants[0] }
        guard let found = variants.first(where: { $0.id == id }) else {
            throw HostError.refused("no variant \(id); variants are \(variants.map(\.id).joined(separator: ", "))")
        }
        return found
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
