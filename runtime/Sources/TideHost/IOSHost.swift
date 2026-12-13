#if os(macOS)
import AppKit
import Foundation
import TideScene

/// What `tide-host serve` and `measure` run on, for a target's platform:
/// the macOS host (`SceneHost`) for macOS, the iOS host (`IOSHost`) for
/// iPhone and iPad. Neither stands in for the other.
@MainActor
public protocol Hosting: AnyObject {
    /// The loaded prototype's catalog.
    var catalog: Catalog { get }
    /// Answers `command`; a refusal is a reply with `error`, never a throw.
    func handle(_ command: HostCommand) -> HostReply
    /// Reloads whenever a source of the prototype is saved, telling
    /// `changed` what each reload did.
    func watch(_ changed: @escaping @MainActor (ReloadReport) -> Void)
}

extension SceneHost: Hosting {
    public var catalog: Catalog { module.catalog }
}

/// The iOS host, run from the Mac: the prototype's library and the iOS
/// host's app (`tide-ios-host`) built for iOS, signed for development and
/// launched as an iOS app on this Mac with Apple silicon, iOS's own UIKit
/// and SwiftUI drawing every session. It answers the same commands as the
/// macOS host, passed to the app over its stdio. A reload rebuilds, signs
/// and relaunches the app, and opens each session again on the run it
/// had: kept where the new state reads it, else reset to its scenario's
/// start with the reason (docs/adr/0007-native-host.md).
@MainActor
public final class IOSHost: Hosting {
    /// The app's bundle identifiers: a Mac runs one instance of an iOS app,
    /// so each host running at once takes one no other app of them holds.
    public static let bundleIDs = ["dev.tidexcode.host"] + (2...8).map { "dev.tidexcode.host.\($0)" }
    /// The runtime package, which holds `tide-ios-host`.
    public static let runtimePackage = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    /// The prototype's library, built for iOS.
    public let builder: Builder
    /// The iOS host's app, built for iOS.
    let app: AppBuild
    let signing: DevelopmentSigning
    /// The identifier this host's app runs under.
    public private(set) var bundleID: String
    private let scratch: URL
    public private(set) var catalog: Catalog
    public private(set) var catalogs: [Catalog] = []
    public private(set) var revision: String
    /// The runtime the app reported at its last launch.
    public private(set) var runtime: HostRuntime
    /// The seconds the last build took, the library's and the app's.
    public private(set) var buildSeconds: Double = 0
    private var running: Launched?
    /// Every open session, as it was last answered: what a relaunch opens
    /// again.
    private var sessions: [String: SessionSummary] = [:]
    private var loads = 0
    private var watcher: SourceWatcher?

    /// Builds, signs and launches the iOS host's app on the prototype
    /// `product` of `package`. `arguments` are the prototype's `swift
    /// build` arguments; `environment` holds the signing credentials.
    /// Refused, naming the fix, when this Mac cannot run it: no signing
    /// credentials, no profile for this Mac, no build.
    public init(package: URL, product: String, arguments: [String] = [], scratch: URL,
                environment: [String: String] = ProcessInfo.processInfo.environment) throws {
        try FileManager.default.createDirectory(at: scratch, withIntermediateDirectories: true)
        self.scratch = scratch
        signing = try DevelopmentSigning(environment, device: try DevelopmentSigning.provisioningUDID(), scratch: scratch)
        _ = try signing.profile(for: IOSHost.bundleIDs[0])
        let sdk = try Command.run(["xcrun", "--sdk", "iphoneos", "--show-sdk-path"]).output.trimmingCharacters(in: .whitespacesAndNewlines)
        let ios = ["--triple", "arm64-apple-ios17.0", "--sdk", sdk]
        let package = package.standardizedFileURL
        builder = Builder(package: package, product: product, arguments: IOSHost.iOSScratch(arguments, package) + ios)
        app = AppBuild(Builder(package: IOSHost.runtimePackage, product: "tide-ios-host",
                               arguments: ["--scratch-path", IOSHost.runtimePackage.appendingPathComponent(".build/ios").path] + ios))
        revision = try SceneHost.digest(package)
        let directory = scratch.appendingPathComponent("app-0")
        var launched: Launched?
        var bundleID = IOSHost.bundleIDs[0]
        for candidate in IOSHost.bundleIDs where !IOSHost.running(candidate) {
            bundleID = candidate
            let bundle = try IOSHost.assemble(builder, app, signing, bundleID: candidate, revision: revision, in: directory)
            buildSeconds = bundle.seconds
            do {
                launched = try Launched(bundle.app, in: directory)
                break
            } catch let error where "\(error)".contains(Launched.alreadyRunning) {
                continue
            }
        }
        guard let launched else {
            throw HostError.load("every identifier of the iOS host's app is running (\(IOSHost.bundleIDs.joined(separator: ", "))): close a host first")
        }
        self.bundleID = bundleID
        (runtime, catalog, catalogs) = (launched.runtime, launched.catalog, launched.catalogs)
        running = launched
    }

    /// Whether an app `bundleID` runs on this Mac now.
    static func running(_ bundleID: String) -> Bool {
        NSWorkspace.shared.runningApplications.contains { $0.bundleIdentifier == bundleID }
    }

    /// The prototype's build arguments with its scratch path kept apart
    /// from the macOS build's: `<path>-ios`, or the package's `.build/ios`.
    static func iOSScratch(_ arguments: [String], _ package: URL) -> [String] {
        var kept: [String] = []
        var scratch = package.appendingPathComponent(".build/ios").path
        var rest = arguments[...]
        while let argument = rest.popFirst() {
            if argument == "--scratch-path", let path = rest.popFirst() { scratch = path + "-ios" } else { kept.append(argument) }
        }
        return kept + ["--scratch-path", scratch]
    }

    public func handle(_ command: HostCommand) -> HostReply {
        let start = Monotonic.now()
        var reply: HostReply
        if command.command == .reload {
            reply = HostReply(reload: reload())
        } else if let running {
            reply = running.ask(command)
            if command.command == .capture, reply.error == nil, let png = reply.png.flatMap({ Data(base64Encoded: $0) }), let path = command.path {
                // The app is sandboxed: the file is written here.
                do { try Session.write(png, to: URL(fileURLWithPath: path)) } catch { reply.error = "\(error)" }
                reply.png = nil
            }
            if reply.error == nil, let session = reply.session {
                sessions[session.id] = command.command == .close ? nil : session
            }
        } else {
            reply = HostReply(error: "the iOS host's app is not running: its last launch failed; save a source to rebuild it")
        }
        // From the command read to the reply read: the app's stdio included.
        reply.ms = Monotonic.since(start)
        reply.id = command.id
        return reply
    }

    /// Rebuilds and signs the app, then relaunches it and opens every
    /// session again on its run. A failed build changes nothing and says
    /// why; `loadMs` is from ending the old app to every session drawn
    /// again.
    public func reload() -> ReloadReport {
        let revision = (try? SceneHost.digest(builder.package)) ?? "unknown"
        loads += 1
        let directory = scratch.appendingPathComponent("app-\(loads)")
        let bundle: (app: URL, seconds: Double)
        do {
            bundle = try IOSHost.assemble(builder, app, signing, bundleID: bundleID, revision: revision, in: directory)
        } catch {
            try? FileManager.default.removeItem(at: directory)
            return ReloadReport(revision: self.revision, buildSeconds: 0, loadMs: 0, sessions: [], error: "\(error)")
        }
        buildSeconds = bundle.seconds
        let start = Monotonic.now()
        running?.end()
        running = nil
        try? FileManager.default.removeItem(at: scratch.appendingPathComponent("app-\(loads - 1)"))
        let launched: Launched
        do {
            launched = try Launched(bundle.app, in: directory)
        } catch {
            return ReloadReport(revision: self.revision, buildSeconds: bundle.seconds, loadMs: Monotonic.since(start), sessions: [], error: "\(error)")
        }
        running = launched
        (runtime, catalog, catalogs) = (launched.runtime, launched.catalog, launched.catalogs)
        self.revision = revision
        var outcomes: [ReloadReport.Outcome] = []
        for (id, session) in sessions.sorted(by: { $0.key < $1.key }) {
            outcomes.append(reopen(session, on: launched))
            if sessions[id] == nil { continue }
            for (name, target) in [(HostCommand.Name.focus, session.presentation.focus), (.scroll, session.presentation.scroll)] where target != nil {
                _ = handle(HostCommand(name, session: id, target: target))
            }
        }
        return ReloadReport(revision: revision, buildSeconds: bundle.seconds, loadMs: Monotonic.since(start), sessions: outcomes)
    }

    /// Opens `session` again in the relaunched app, in its variant, on the
    /// run it had (`IOSCommand.restore`).
    private func reopen(_ session: SessionSummary, on launched: Launched) -> ReloadReport.Outcome {
        var line = (try? JSONSerialization.jsonObject(with: JSONEncoder().encode(
            HostCommand(.open, session: session.id, scenario: session.scenario, variant: session.variant)
        ))) as? [String: Any] ?? [:]
        line["restore"] = try? JSONSerialization.jsonObject(with: JSONEncoder().encode(session.run))
        let reply = launched.ask(line: (try? JSONSerialization.data(withJSONObject: line)) ?? Data())
        guard reply.error == nil, let summary = reply.session else {
            sessions[session.id] = nil
            return .init(session: session.id, kept: false, reset: "not opened again: \(reply.error ?? "no session answered")")
        }
        sessions[session.id] = summary
        return reply.reload?.sessions.first ?? .init(session: session.id, kept: false, reset: "the app answered no outcome")
    }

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

    /// Ends the app and removes what it was built into.
    public func close() {
        watcher = nil
        running?.end()
        running = nil
        sessions = [:]
        try? FileManager.default.removeItem(at: scratch)
    }

    /// The pid of the app running now.
    public var pid: Int32? { running?.runtime.pid }

    /// Builds the library, and the app when the runtime changed, for iOS,
    /// and puts them in an app bundle in `directory`, signed: an iOS app as
    /// a Mac runs one, inside its wrapper. Answers the wrapper and the
    /// builds' seconds.
    static func assemble(_ library: Builder, _ app: AppBuild, _ signing: DevelopmentSigning, bundleID: String, revision: String, in directory: URL) throws -> (app: URL, seconds: Double) {
        let built = try library.build()
        let (executable, seconds) = try app.executable()
        return (try bundle(built.library, executable, signing, bundleID: bundleID, revision: revision, in: directory), built.seconds + seconds)
    }

    /// Puts `library` and the app's `executable` in a signed app bundle in
    /// `directory`; answers its wrapper.
    static func bundle(_ built: URL, _ executable: URL, _ signing: DevelopmentSigning, bundleID: String, revision: String, in directory: URL) throws -> URL {
        let files = FileManager.default
        try? files.removeItem(at: directory)
        let wrapper = directory.appendingPathComponent("TideHost.app")
        let bundle = wrapper.appendingPathComponent("Wrapper/TideHost.app")
        let frameworks = bundle.appendingPathComponent("Frameworks")
        try files.createDirectory(at: frameworks, withIntermediateDirectories: true)
        try files.copyItem(at: executable, to: bundle.appendingPathComponent("tide-ios-host"))
        let library = frameworks.appendingPathComponent(built.lastPathComponent)
        try files.copyItem(at: built, to: library)
        // SwiftPM's resource bundles, where `Bundle.module` finds them in an
        // app: beside its executable.
        for resource in (try? files.contentsOfDirectory(at: built.deletingLastPathComponent(), includingPropertiesForKeys: nil)) ?? []
        where resource.pathExtension == "bundle" {
            try files.copyItem(at: resource, to: bundle.appendingPathComponent(resource.lastPathComponent))
        }
        try PropertyListSerialization.data(fromPropertyList: info(bundleID: bundleID, library: library.lastPathComponent, revision: revision), format: .xml, options: 0)
            .write(to: bundle.appendingPathComponent("Info.plist"))
        try signing.sign(bundle, bundleID: bundleID, libraries: [library], scratch: directory)
        try files.createSymbolicLink(atPath: wrapper.appendingPathComponent("WrappedBundle").path, withDestinationPath: "Wrapper/TideHost.app")
        return wrapper
    }

    /// The app's Info.plist: an iOS app for iPhone and iPad, with one scene,
    /// naming its library and the revision it was built from.
    static func info(bundleID: String, library: String, revision: String) -> [String: Any] {
        [
            "CFBundleExecutable": "tide-ios-host",
            "CFBundleIdentifier": bundleID,
            "CFBundleName": "Tide Host",
            "CFBundlePackageType": "APPL",
            "CFBundleShortVersionString": "1.0",
            "CFBundleVersion": "1",
            "CFBundleSupportedPlatforms": ["iPhoneOS"],
            "MinimumOSVersion": "17.0",
            "UIDeviceFamily": [1, 2],
            "LSRequiresIPhoneOS": true,
            "UILaunchScreen": [String: Any](),
            "UIApplicationSceneManifest": ["UIApplicationSupportsMultipleScenes": false],
            "TideLibrary": library,
            "TideRevision": revision,
        ]
    }
}

/// The iOS host's app's executable, built for iOS again only when the
/// runtime's sources changed: a prototype's edit leaves it as it is.
@MainActor
final class AppBuild {
    let builder: Builder
    private var built: (digest: String, file: URL)?

    init(_ builder: Builder) { self.builder = builder }

    /// The executable, and the seconds its build took now: none when the
    /// runtime is as it was built.
    func executable() throws -> (URL, Double) {
        let digest = try SceneHost.digest(builder.package)
        if let built, built.digest == digest { return (built.file, 0) }
        let (file, seconds) = try builder.build("tide-ios-host")
        built = (digest, file)
        return (file, seconds)
    }
}

/// The iOS host's app, launched: its stdio, through two named pipes in its
/// directory, and its process, which `end` stops.
@MainActor
final class Launched {
    let runtime: HostRuntime
    let catalog: Catalog
    let catalogs: [Catalog]
    private let input: FileHandle
    private let lines: Lines
    private let errors: URL
    /// How long a command may take before the app is taken for hung.
    static let patience: TimeInterval = 60
    /// What `open` says when an instance of the app runs already.
    static let alreadyRunning = "-10670"

    /// Launches `app` as a new instance, its stdin and stdout pipes in
    /// `directory`, and reads its runtime and catalog.
    init(_ app: URL, in directory: URL) throws {
        let (stdin, stdout) = (directory.appendingPathComponent("stdin"), directory.appendingPathComponent("stdout"))
        errors = directory.appendingPathComponent("stderr.log")
        for pipe in [stdin, stdout] {
            try? FileManager.default.removeItem(at: pipe)
            guard mkfifo(pipe.path, 0o600) == 0 else { throw HostError.load("no pipe at \(pipe.path): \(String(cString: strerror(errno)))") }
        }
        // Opened for reading and writing, neither end waits for the app's.
        let write = Darwin.open(stdin.path, O_RDWR), read = Darwin.open(stdout.path, O_RDWR)
        guard write >= 0, read >= 0 else { throw HostError.load("the app's pipes do not open: \(String(cString: strerror(errno)))") }
        input = FileHandle(fileDescriptor: write, closeOnDealloc: true)
        lines = Lines(FileHandle(fileDescriptor: read, closeOnDealloc: true))
        let opened = try Command.run(["open", "-n", "--stdin", stdin.path, "--stdout", stdout.path, "--stderr", errors.path, app.path])
        guard opened.status == 0 else {
            throw HostError.load("the iOS host's app did not launch: \(opened.output.trimmingCharacters(in: .whitespacesAndNewlines)) (an iOS app runs only on a Mac with Apple silicon, signed for it)")
        }
        guard let first = lines.next(within: Launched.patience) else {
            throw HostError.load("the iOS host's app wrote nothing within \(Int(Launched.patience)) s: \(Launched.tail(errors))")
        }
        guard let runtime = try? JSONDecoder().decode(HostRuntime.self, from: Data(first.utf8)) else {
            throw HostError.load("the iOS host's app did not start: \(first) \(Launched.tail(errors))")
        }
        self.runtime = runtime
        guard let line = lines.next(within: Launched.patience), let ready = try? JSONDecoder().decode(HostReply.self, from: Data(line.utf8)),
              let catalog = ready.catalog
        else {
            kill(runtime.pid, SIGKILL)
            throw HostError.load("the iOS host's app answered no catalog: \(Launched.tail(errors))")
        }
        self.catalog = catalog
        catalogs = ready.catalogs ?? [catalog]
    }

    func ask(_ command: HostCommand) -> HostReply {
        ask(line: (try? JSONEncoder().encode(command)) ?? Data())
    }

    /// Writes `line`, a command, and reads the reply.
    func ask(line: Data) -> HostReply {
        input.write(line + Data("\n".utf8))
        guard let answer = lines.next(within: Launched.patience) else {
            let alive = kill(runtime.pid, 0) == 0
            return HostReply(error: "the iOS host's app \(alive ? "did not answer within \(Int(Launched.patience)) s" : "has ended"): \(Launched.tail(errors))")
        }
        return (try? JSONDecoder().decode(HostReply.self, from: Data(answer.utf8))) ?? HostReply(error: "the iOS host's app answered no reply: \(answer)")
    }

    /// Ends the app: asked first, by the end of its input, then by a
    /// signal; waited for, so a relaunch never meets it.
    func end() {
        try? input.close()
        let deadline = Date().addingTimeInterval(2)
        while kill(runtime.pid, 0) == 0, Date() < deadline { usleep(10_000) }
        if kill(runtime.pid, 0) == 0 {
            kill(runtime.pid, SIGKILL)
            while kill(runtime.pid, 0) == 0 { usleep(10_000) }
        }
    }

    static func tail(_ file: URL) -> String {
        let text = (try? String(contentsOf: file, encoding: .utf8)) ?? ""
        return text.split(separator: "\n").suffix(5).joined(separator: " | ")
    }
}

/// Lines read from a handle on a thread of their own, waited for with a
/// deadline.
final class Lines: @unchecked Sendable {
    private var buffered: [String] = []
    private let lock = NSCondition()

    init(_ handle: FileHandle) {
        Thread.detachNewThread { [weak self] in
            var pending = Data()
            while true {
                let chunk = handle.availableData
                if chunk.isEmpty { return }
                // Only the new bytes are searched: a line can be megabytes
                // (a PNG, base64).
                var start = pending.count
                pending.append(chunk)
                while let newline = pending[start...].firstIndex(of: 10) {
                    let line = String(decoding: pending[pending.startIndex..<newline], as: UTF8.self)
                    pending = Data(pending[(newline + 1)...])
                    start = 0
                    guard let self else { return }
                    self.lock.lock()
                    self.buffered.append(line)
                    self.lock.signal()
                    self.lock.unlock()
                }
            }
        }
    }

    /// The next line, or nil when none comes within `seconds`.
    func next(within seconds: TimeInterval) -> String? {
        let deadline = Date().addingTimeInterval(seconds)
        lock.lock()
        defer { lock.unlock() }
        while buffered.isEmpty {
            if !lock.wait(until: deadline) { return nil }
        }
        return buffered.removeFirst()
    }
}
#endif
