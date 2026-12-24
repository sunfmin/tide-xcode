#if os(macOS)
import Foundation
import TideScene

/// The macOS host drawing in a process of its own, `tide-host draw`, which
/// `captures` runs on: what ends or hangs the drawing costs a session, not
/// the run. This process builds the prototype's library once and loads
/// none of it, so each launch draws the same build
/// (docs/adr/0030-mac-captures-in-their-own-process.md). A variant whose
/// language gives a text another line than this Mac's is drawn in a process
/// started in it, in place of the one running, its sessions with it
/// (docs/adr/0161).
@MainActor
public final class MacHost: Hosting {
    public let platform = HostPlatform.macOS
    public let catalog: Catalog
    public let revision: String
    /// The program and arguments that launch the drawing process.
    private let command: [String]
    /// Its temporary directory, removed with this host's `scratch`.
    private let scratch: URL
    /// How long a command, or a launch, may take before the drawing process
    /// is taken for hung.
    var patience: TimeInterval
    private var drawing: Drawing
    /// The language it was started in; none, this Mac's.
    private var language: String?
    /// Why the drawing process answers no more, until it is launched again.
    public private(set) var stopped: Stop?

    /// Builds `builder`'s prototype and launches `executable`, a
    /// `tide-host`, to draw it. A command it does not answer within
    /// `patience` seconds, the iOS host's when not given, is taken for hung.
    public init(_ builder: Builder, executable: URL, scratch: URL, patience: TimeInterval? = nil) throws {
        try FileManager.default.createDirectory(at: scratch, withIntermediateDirectories: true)
        revision = try SceneHost.digest(builder.package)
        command = [executable.path, "draw", "--package", builder.package.path, "--product", builder.product,
                   "--library", try builder.build().library.path, "--revision", revision]
        self.scratch = scratch
        self.patience = patience ?? Launched.patience
        Mark(.draw).say()
        (drawing, catalog) = try MacHost.launch(command, scratch, self.patience)
    }

    /// The pid of the drawing process.
    public var pid: Int32 { drawing.process.processIdentifier }

    public func handle(_ command: HostCommand) -> HostReply {
        guard stopped == nil else { return HostReply(error: "the macOS host's drawing process has stopped") }
        if let wanted = command.drawn(in: catalog.variants).map(language(for:)), wanted != language {
            language = wanted
            do { try relaunch() } catch {
                stopped = .hung
                return HostReply(error: "\(error)")
            }
        }
        let asked = "`\(command.command.rawValue)`\(command.session.map { " of session \($0)" } ?? "")"
        switch drawing.ask(command, patience) {
        case .said(let reply):
            return reply
        case .silent:
            stopped = .hung
            return HostReply(error: "the macOS host did not answer within \(Int(patience)) s, in \(asked)")
        case .ended:
            let process = drawing.process
            let signal = process.terminationStatus
            if process.terminationReason == .uncaughtSignal, [SIGTERM, SIGKILL, SIGINT, SIGHUP].contains(signal) {
                stopped = .killed
                return HostReply(error: "the macOS host was ended by signal \(signal), which another process sent (a memory guard, a `kill`), in \(asked)")
            }
            let (crash, why) = drawing.ending()
            stopped = .ended(crash)
            return HostReply(error: "the macOS host has ended in \(asked): \(why)")
        }
    }

    public func relaunch() throws {
        drawing.end()
        (drawing, _) = try MacHost.launch(command + AppLanguage.arguments(language, after: Locale.preferredLanguages), scratch, patience)
        stopped = nil
    }

    public func language(for variant: Variant) -> String? {
        AppLanguage.toStart(in: Locale(identifier: variant.locale), besides: Locale.Language(identifier: Locale.preferredLanguages.first ?? "en"))
    }

    /// Draws one build: a saved source is the next run's.
    public func watch(_ changed: @escaping @MainActor (ReloadReport) -> Void) {}

    /// Ends the drawing process.
    public func close() { drawing.end() }

    private static func launch(_ command: [String], _ scratch: URL, _ patience: TimeInterval) throws -> (Drawing, Catalog) {
        let drawing = try Drawing(command, scratch)
        switch drawing.next(patience) {
        case .said(let ready):
            if let catalog = ready.catalog { return (drawing, catalog) }
            drawing.end()
            throw ready.fault ?? HostError.load(ready.error ?? "the macOS host answered no catalog")
        case .silent:
            drawing.end()
            throw HostError.load("the macOS host did not start within \(Int(patience)) s")
        case .ended:
            throw HostError.load("the macOS host ended while starting: \(drawing.ending().why)")
        }
    }
}

/// A launched `tide-host draw`: commands in, replies out, its stderr this
/// process's own.
@MainActor
private final class Drawing {
    enum Answer { case said(HostReply), silent, ended }

    let process = Process()
    let launched = Date()
    /// Its temporary directory.
    private let scratch: URL
    private let input = Pipe()
    private let lines: Lines

    init(_ command: [String], _ scratch: URL) throws {
        self.scratch = scratch
        let output = Pipe()
        process.executableURL = URL(fileURLWithPath: command[0])
        process.arguments = Array(command.dropFirst())
        // It is ended, not asked to leave: what it writes goes with `scratch`.
        process.environment = ProcessInfo.processInfo.environment.merging(["TMPDIR": scratch.path]) { $1 }
        (process.standardInput, process.standardOutput) = (input, output)
        // A command written to one that has ended is an error, not SIGPIPE.
        _ = fcntl(input.fileHandleForWriting.fileDescriptor, F_SETNOSIGPIPE, 1)
        try process.run()
        lines = Lines(output.fileHandleForReading)
    }

    func ask(_ command: HostCommand, _ patience: TimeInterval) -> Answer {
        let line = ((try? JSONEncoder().encode(command)) ?? Data()) + Data("\n".utf8)
        try? input.fileHandleForWriting.write(contentsOf: line)
        return next(patience)
    }

    /// Its next reply. What a prototype prints is passed over.
    func next(_ patience: TimeInterval) -> Answer {
        let deadline = Date().addingTimeInterval(patience)
        while let line = lines.next(within: max(0, deadline.timeIntervalSinceNow)) {
            if let reply = try? JSONDecoder().decode(HostReply.self, from: Data(line.utf8)) { return .said(reply) }
        }
        guard Date() < deadline else { return .silent }
        process.waitUntilExit()
        return .ended
    }

    /// Why it ended, once it has: the crash, when it was one, and that in
    /// words. A crash is as the process accounts for it itself; one that
    /// could not (a thread but the main one overflowed its stack) is as
    /// macOS reports it, which takes 0.3 s of a Mac's process, or never
    /// comes (`CrashReport.missing`).
    func ending() -> (crash: CrashReport?, why: String) {
        let status = process.terminationStatus
        guard process.terminationReason == .uncaughtSignal else { return (nil, "it exited \(status)") }
        let (name, pid, patience) = (process.executableURL!.lastPathComponent, process.processIdentifier, 5.0)
        let crash = CrashAccount.read(of: pid, in: scratch)
            ?? CrashReport.newest(of: name, pid: pid, bundleID: nil, since: launched, patience: patience)
        return (crash, crash?.summary ?? "it was ended by signal \(status) and left no account, and \(CrashReport.missing(of: name, within: patience))")
    }

    func end() {
        if process.isRunning { kill(process.processIdentifier, SIGKILL) }
        process.waitUntilExit()
    }
}
#endif
