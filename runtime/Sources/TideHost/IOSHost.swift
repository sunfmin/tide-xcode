#if os(macOS)
import AppKit
import Foundation
import TideScene

/// What `tide-host serve`, `captures`, `replay` and `measure` run on, for
/// a target's platform: the macOS host (`SceneHost`) for macOS, the iOS
/// host (`IOSHost`) for iPhone and iPad. Neither stands in for the other.
@MainActor
public protocol Hosting: AnyObject {
    /// The platform whose variants this host draws, and only those.
    var platform: HostPlatform { get }
    /// The loaded prototype's catalog.
    var catalog: Catalog { get }
    /// The digest of the sources the loaded prototype was built from.
    var revision: String { get }
    /// Answers `command`; a refusal is a reply with `error`, never a throw.
    func handle(_ command: HostCommand) -> HostReply
    /// Reloads whenever a source of the prototype is saved, telling
    /// `changed` what each reload did.
    func watch(_ changed: @escaping @MainActor (ReloadReport) -> Void)
}

extension SceneHost: Hosting {
    public var platform: HostPlatform { Session.host }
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
    public let platform = HostPlatform.iOS
    /// The app's bundle identifiers: a Mac runs one instance of an iOS app,
    /// so each host running at once takes one no other app of them holds.
    public static let bundleIDs = ["dev.tidexcode.host"] + (2...8).map { "dev.tidexcode.host.\($0)" }
    /// The runtime package the running host was built from, which holds
    /// `tide-ios-host`: tide-xcode's cache, where it builds the hosts
    /// (docs/adr/0019-host-in-tide-xcode.md), never the project; `runtime/`
    /// for the host's own tests.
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
    /// The iPhone or iPad the app runs on; nil on this Mac.
    public let device: Device?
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
    /// With `device`, the app runs on that iPhone or iPad instead of this
    /// Mac: signed for it, installed and launched there by `devicectl`.
    public init(package: URL, product: String, arguments: [String] = [], scratch: URL, device: Device? = nil,
                environment: [String: String] = ProcessInfo.processInfo.environment) throws {
        try FileManager.default.createDirectory(at: scratch, withIntermediateDirectories: true)
        self.scratch = scratch
        self.device = device
        signing = try DevelopmentSigning(environment, device: try device?.udid ?? DevelopmentSigning.provisioningUDID(), scratch: scratch)
        _ = try signing.profile(for: IOSHost.bundleIDs[0])
        let sdk = try Command.run(["xcrun", "--sdk", "iphoneos", "--show-sdk-path"]).output.trimmingCharacters(in: .whitespacesAndNewlines)
        let ios = ["--triple", "arm64-apple-ios17.0", "--sdk", sdk]
        let package = package.standardizedFileURL
        builder = Builder(package: package, product: product, arguments: IOSHost.iOSScratch(arguments, package) + ios)
        app = AppBuild(Builder(package: IOSHost.runtimePackage, product: "tide-ios-host",
                               arguments: ["--scratch-path", IOSHost.runtimePackage.appendingPathComponent(".build/ios").path] + ios))
        revision = try SceneHost.digest(package)
        let directory = scratch.appendingPathComponent("app-0")
        let (builder, app, signing, revision) = (builder, app, signing, revision)
        let (launched, bundleID, seconds) = try IOSHost.launch(IOSHost.bundleIDs, on: device, in: directory) {
            try IOSHost.assemble(builder, app, signing, bundleID: $0, revision: revision, in: directory)
        }
        (self.bundleID, buildSeconds) = (bundleID, seconds)
        (runtime, catalog, catalogs) = (launched.runtime, launched.catalog, launched.catalogs)
        running = launched
    }

    /// The app launched under the first of `candidates` no app runs, built
    /// and signed for it by `assemble`, the first's given as `first` when
    /// built already; with the identifier and the build's seconds. A device
    /// runs the first alone, ending what ran under it: it is one host's at
    /// a time. When every one runs, the apps among them whose host is gone
    /// are ended first (`reclaim`), and their identifiers tried.
    static func launch(_ candidates: [String], first: (app: URL, seconds: Double)? = nil, on device: Device?, in directory: URL,
                       assemble: (String) throws -> (app: URL, seconds: Double)) throws -> (Launched, String, Double) {
        var reclaimed: [String] = []
        for pass in 0..<2 {
            for (index, candidate) in (device == nil ? candidates : [candidates[0]]).enumerated()
            where device != nil || (pass == 0 ? (index == 0 && first != nil) || !IOSHost.running(candidate) : reclaimed.contains(candidate)) {
                let bundle = try index == 0 ? first ?? assemble(candidate) : assemble(candidate)
                do {
                    return (try Launched.start(bundle.app, bundleID: candidate, on: device, in: directory), candidate, bundle.seconds)
                } catch let error where "\(error)".contains(Launched.alreadyRunning) {
                    continue
                }
            }
            if device != nil { break }
            reclaimed = reclaim(candidates)
            if reclaimed.isEmpty { break }
        }
        throw HostError.load("every identifier of the iOS host's app is running (\(IOSHost.bundleIDs.joined(separator: ", "))): close a host first")
    }

    /// Whether an app `bundleID` runs on this Mac now.
    static func running(_ bundleID: String) -> Bool {
        NSWorkspace.shared.runningApplications.contains { $0.bundleIdentifier == bundleID }
    }

    /// Ends each app of `bundleIDs` running on this Mac whose host is gone
    /// (`hostGone`), saying so on stderr; answers their identifiers.
    static func reclaim(_ bundleIDs: [String]) -> [String] {
        var ended: [String] = []
        for app in NSWorkspace.shared.runningApplications {
            guard let id = app.bundleIdentifier, bundleIDs.contains(id), hostGone(app.processIdentifier) else { continue }
            let pid = app.processIdentifier
            kill(pid, SIGKILL)
            let deadline = Date().addingTimeInterval(5)
            while kill(pid, 0) == 0, Date() < deadline { usleep(10_000) }
            FileHandle.standardError.write(Data("tide-host: ended the iOS host's app \(pid) (\(id)), whose host is gone: its identifier is free\n".utf8))
            ended.append(id)
        }
        return ended
    }

    /// Whether the app `pid`'s host is gone: its stdin, the named pipe its
    /// host writes, has no writer. A reader opened anew reads the end of a
    /// pipe with no writer, and EAGAIN while one holds it; kqueue and poll
    /// say neither on macOS. A pipe with bytes waiting is left as it is,
    /// not read.
    static func hostGone(_ pid: Int32) -> Bool {
        var info = vnode_fdinfowithpath()
        guard proc_pidfdinfo(pid, 0, PROC_PIDFDVNODEPATHINFO, &info, Int32(MemoryLayout<vnode_fdinfowithpath>.size)) > 0,
              info.pvip.vip_vi.vi_stat.vst_mode & S_IFMT == S_IFIFO
        else { return false }
        let path = withUnsafeBytes(of: info.pvip.vip_path) { String(cString: $0.bindMemory(to: CChar.self).baseAddress!) }
        let pipe = Darwin.open(path, O_RDONLY | O_NONBLOCK)
        guard pipe >= 0 else { return false }
        defer { Darwin.close(pipe) }
        var waiting: Int32 = 0
        var byte: UInt8 = 0
        // FIONREAD, `_IOR('f', 127, int)`, which Swift does not import.
        let bytesWaiting: UInt = 0x4004_667F
        return ioctl(pipe, bytesWaiting, &waiting) == 0 && waiting == 0 && Darwin.read(pipe, &byte, 1) == 0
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
            reply = running.ask(command, doing: doing(command))
            if command.command == .catalog { reply.runtime = runtime }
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

    /// What `command` asks the app, as its error names it: the command, its
    /// session, and the scenario and variant it draws.
    func doing(_ command: HostCommand) -> String {
        let open = command.session.flatMap { sessions[$0] }
        var said = ["`\(command.command.rawValue)`"]
        if let session = command.session { said.append("of session \(session)") }
        if let scenario = command.scenario ?? open?.scenario { said.append("scenario \(scenario)") }
        if let variant = command.store?.id ?? command.variant ?? open?.variant { said.append("variant \(variant)") }
        return said.joined(separator: ", ")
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
        // An app that crashed is listed as running a while after it ended,
        // more than 30 s, while macOS writes its report: then the app is
        // launched under another identifier no app holds.
        let launched: Launched
        do {
            (launched, bundleID, _) = try IOSHost.launch([bundleID] + IOSHost.bundleIDs.filter { $0 != bundleID }, first: bundle, on: device, in: directory) {
                try IOSHost.assemble(self.builder, self.app, self.signing, bundleID: $0, revision: revision, in: directory)
            }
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
    /// run it had (`HostCommand.restore`).
    private func reopen(_ session: SessionSummary, on launched: Launched) -> ReloadReport.Outcome {
        var open = HostCommand(.open, session: session.id, scenario: session.scenario, variant: session.variant)
        open.restore = session.run
        let reply = launched.ask(open, doing: doing(open))
        guard reply.error == nil, let summary = reply.session else {
            sessions[session.id] = nil
            return .init(session: session.id, kept: false, reset: "not opened again: \(reply.error ?? "no session answered")")
        }
        sessions[session.id] = summary
        return reply.reload?.sessions.first ?? .init(session: session.id, kept: false, reset: "the app answered no outcome")
    }

    public func watch(_ changed: @escaping @MainActor (ReloadReport) -> Void) {
        watcher = SourceWatcher(builder.sources) { [weak self] in
            if let self { changed(self.reload()) }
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
    /// a Mac runs one, inside its wrapper. The signing's keychain is made
    /// while they build. Answers the wrapper and the builds' seconds.
    static func assemble(_ library: Builder, _ app: AppBuild, _ signing: DevelopmentSigning, bundleID: String, revision: String, in directory: URL) throws -> (app: URL, seconds: Double) {
        let files = FileManager.default
        try? files.removeItem(at: directory)
        try files.createDirectory(at: directory, withIntermediateDirectories: true)
        var seconds = 0.0
        _ = try signing.sign(bundleID: bundleID, scratch: directory) {
            let built = try build(library: library.build, app: app.executable)
            seconds = built.seconds
            return try bundle(built.library, built.executable, bundleID: bundleID, revision: revision, in: directory)
        }
        let wrapper = directory.appendingPathComponent("TideHost.app")
        try files.createSymbolicLink(atPath: wrapper.appendingPathComponent("WrappedBundle").path, withDestinationPath: "Wrapper/TideHost.app")
        return (wrapper, seconds)
    }

    /// Builds the library, then the app's executable; answers both and the
    /// seconds their builds took together.
    static func build(library: () throws -> (library: URL, seconds: Double), app: () throws -> (URL, Double)) throws -> (library: URL, executable: URL, seconds: Double) {
        let built = try library()
        let (executable, seconds) = try app()
        return (built.library, executable, built.seconds + seconds)
    }

    /// Puts `library` and the app's `executable` in an app bundle, unsigned,
    /// in its wrapper in `directory`; answers the bundle and its library.
    static func bundle(_ built: URL, _ executable: URL, bundleID: String, revision: String, in directory: URL) throws -> (app: URL, libraries: [URL]) {
        let files = FileManager.default
        let bundle = directory.appendingPathComponent("TideHost.app/Wrapper/TideHost.app")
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
        return (bundle, [library])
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

/// A physical iPhone or iPad the iOS host's app runs on: its UDID, and the
/// Mac it is paired with when that is another, reached by SSH. The app
/// answers the host's commands over its stdio, which `devicectl device
/// process launch --console` connects to its stdout; each command is a file
/// `devicectl device copy to` writes into its inbox, as the console carries
/// no input (docs/adr/0017-ios-host.md).
public struct Device: Equatable, Sendable {
    /// The device's UDID, as `xcrun devicectl list devices` shows it.
    public var udid: String
    /// The SSH host the device is paired with; nil for this Mac.
    public var via: String?

    public init(udid: String, via: String? = nil) {
        self.udid = udid
        self.via = via
    }

    /// `<udid>` or `<udid>@<ssh host>`.
    public init(_ text: String) throws {
        let parts = text.split(separator: "@", maxSplits: 1, omittingEmptySubsequences: false).map(String.init)
        guard let udid = parts.first, !udid.isEmpty, parts.count == 1 || !parts[1].isEmpty else {
            throw HostError.refused("--device takes <udid> or <udid>@<ssh host>, the UDID as `xcrun devicectl list devices` shows it")
        }
        self.init(udid: udid, via: parts.count == 2 ? parts[1] : nil)
    }

    /// `arguments` as they run on the Mac the device is paired with.
    func command(_ arguments: [String]) -> [String] {
        guard let via else { return arguments }
        // SSH hands the remote shell one line: each word quoted.
        return ["ssh", "-o", "BatchMode=yes", via, "--"] + arguments.map { "'" + $0.replacingOccurrences(of: "'", with: "'\\''") + "'" }
    }

    /// The `devicectl` command line that does `arguments` on this device.
    func devicectl(_ arguments: [String]) -> [String] { command(local(arguments)) }

    private func local(_ arguments: [String]) -> [String] {
        ["xcrun", "devicectl", "device"] + arguments.prefix(2) + ["--device", udid] + arguments.dropFirst(2)
    }

    /// Where a file bound for the device is put first, on the Mac it is
    /// paired with: relative to the remote home, where SSH starts commands.
    private func staged(_ name: String, local directory: URL) -> String {
        via == nil ? directory.appendingPathComponent(name).path : ".cache/tide-xcode/\(name)"
    }

    /// Gives the app `bundleID` its `sequence`th command, `line`, in its
    /// inbox, staged first in `directory` or the paired Mac's cache.
    func send(_ line: String, _ sequence: Int, to bundleID: String, staging directory: URL) throws {
        let file = staged("command", local: directory)
        let copy = local(["copy", "to", "--domain-type", "appDataContainer", "--domain-identifier", bundleID,
                          "--source", file, "--destination", CommandLoop.inboxPath, "-q"])
        // One command line wherever it runs: the line written, then copied.
        let ran = try Command.run(command(["sh", "-c", "printf '%s' \"$1\" > \"$2\" && shift 2 && exec \"$@\"", "sh",
                                           CommandLoop.inboxLine(sequence, line), file] + copy))
        guard ran.status == 0 else { throw HostError.load("the command was not copied to \(udid): \(ran.output.trimmingCharacters(in: .whitespacesAndNewlines))") }
    }

    /// Installs the signed `app` (the bundle itself, not the Mac's wrapper)
    /// on the device, copied first to the Mac it is paired with.
    func install(_ app: URL) throws {
        let path = staged(app.lastPathComponent, local: app.deletingLastPathComponent())
        if let via {
            for step in [command(["mkdir", "-p", ".cache/tide-xcode"]), ["rsync", "-a", "--delete", app.path + "/", "\(via):\(path)/"]] {
                let ran = try Command.run(step)
                guard ran.status == 0 else { throw HostError.load("the app was not copied to \(via): \(ran.output.trimmingCharacters(in: .whitespacesAndNewlines))") }
            }
        }
        let installed = try Command.run(devicectl(["install", "app", path]))
        guard installed.status == 0 else {
            throw HostError.load("the iOS host's app did not install on \(udid): \(installed.output.trimmingCharacters(in: .whitespacesAndNewlines)) (unlocked, developer mode on, listed by the team's profile)")
        }
    }
}

/// The iOS host's app, launched: on this Mac through two named pipes in
/// its directory, or on a device through `devicectl`'s console; its
/// process, which `end` stops.
@MainActor
final class Launched {
    let runtime: HostRuntime
    let catalog: Catalog
    let catalogs: [Catalog]
    /// Gives the app one command line; ends its input.
    private let send: (Data) throws -> Void
    private let close: () -> Void
    private let lines: Lines
    private let errors: URL
    /// Whether the app still runs, and how it is stopped when it does not
    /// end with its input.
    private let alive: () -> Bool
    private let stop: () -> Void
    private let bundleID: String
    /// When it was launched: a crash report of it is written after.
    private let launched: Date
    /// How long a command may take before the app is taken for hung.
    static let patience: TimeInterval = 60
    /// What an app that wrote nothing at launch is refused with.
    static let silent = "wrote nothing within"

    /// Launches `app` as `init` does, and once more when it writes nothing
    /// at launch, saying so on stderr: on a loaded Mac its first write of a
    /// preference has hung in cfprefsd for 20 minutes, while the next
    /// launch started at once (docs/adr/0021-captures.md).
    static func start(_ app: URL, bundleID: String, on device: Device?, in directory: URL) throws -> Launched {
        do {
            return try Launched(app, bundleID: bundleID, on: device, in: directory)
        } catch let error where "\(error)".contains(silent) {
            FileHandle.standardError.write(Data("tide-host: \(error); launching it again, once\n".utf8))
            return try Launched(app, bundleID: bundleID, on: device, in: directory)
        }
    }
    /// What `open` says when an instance of the app runs already.
    static let alreadyRunning = "-10670"

    /// Launches `app` as a new instance, on `device` or this Mac, its
    /// stdio's files in `directory`, and reads its runtime and catalog.
    init(_ app: URL, bundleID: String, on device: Device?, in directory: URL) throws {
        let errors = directory.appendingPathComponent("stderr.log")
        let launched = Date()
        let send: (Data) throws -> Void, close: () -> Void, lines: Lines, alive: () -> Bool, stop: () -> Void
        // The app's pid on this Mac, once it says it.
        var pid: Int32 = 0
        if let device {
            try device.install(app.appendingPathComponent("WrappedBundle").resolvingSymlinksInPath())
            let process = Process()
            process.executableURL = URL(fileURLWithPath: "/usr/bin/env")
            process.arguments = device.devicectl(["process", "launch", "--console", "--terminate-existing", bundleID, CommandLoop.inboxArgument])
            let stdout = Pipe()
            FileManager.default.createFile(atPath: errors.path, contents: nil)
            (process.standardInput, process.standardOutput) = (FileHandle.nullDevice, stdout)
            process.standardError = try FileHandle(forWritingTo: errors)
            try process.run()
            lines = Lines(stdout.fileHandleForReading)
            var sent = 0
            send = { line in
                sent += 1
                try device.send(String(decoding: line, as: UTF8.self), sent, to: bundleID, staging: directory)
            }
            close = { [send] in try? send(Data(CommandLoop.end.utf8)) }
            alive = { process.isRunning }
            stop = {
                process.terminate()
                process.waitUntilExit()
            }
        } else {
            let (stdin, stdout) = (directory.appendingPathComponent("stdin"), directory.appendingPathComponent("stdout"))
            for pipe in [stdin, stdout] {
                try? FileManager.default.removeItem(at: pipe)
                guard mkfifo(pipe.path, 0o600) == 0 else { throw HostError.load("no pipe at \(pipe.path): \(String(cString: strerror(errno)))") }
            }
            // Opened for reading and writing, neither end waits for the app's.
            let write = Darwin.open(stdin.path, O_RDWR), read = Darwin.open(stdout.path, O_RDWR)
            guard write >= 0, read >= 0 else { throw HostError.load("the app's pipes do not open: \(String(cString: strerror(errno)))") }
            let input = FileHandle(fileDescriptor: write, closeOnDealloc: true)
            send = { input.write($0 + Data("\n".utf8)) }
            close = { try? input.close() }
            lines = Lines(FileHandle(fileDescriptor: read, closeOnDealloc: true))
            let opened = try Command.run(["open", "-n", "--stdin", stdin.path, "--stdout", stdout.path, "--stderr", errors.path, app.path])
            guard opened.status == 0 else {
                throw HostError.load("the iOS host's app did not launch: \(opened.output.trimmingCharacters(in: .whitespacesAndNewlines)) (an iOS app runs only on a Mac with Apple silicon, signed for it)")
            }
            // Before it says its pid, the app is the one launched under
            // its identifier.
            alive = { pid > 0 ? kill(pid, 0) == 0 : Launched.instance(bundleID, since: launched) != nil }
            stop = {
                if pid == 0, let app = Launched.instance(bundleID, since: launched) { pid = app.processIdentifier }
                guard pid > 0 else { return }
                kill(pid, SIGKILL)
                while kill(pid, 0) == 0 { usleep(10_000) }
            }
        }
        // On a device, `devicectl`'s own lines come before the runtime.
        var said: [String] = []
        guard let first = Launched.next(lines, skipped: &said) else {
            let ended = !alive()
            // Where its main thread is, read before it is ended.
            let stuck = device == nil ? Launched.instance(bundleID, since: launched).flatMap { Launched.mainThread(of: $0.processIdentifier) } : nil
            // Never left running: it would hold its identifier and the
            // machine until a watchdog ends it.
            stop()
            let printed = Launched.console(said, errors)
            if ended, device == nil, let crash = CrashReport.newest(of: "tide-ios-host", pid: nil, bundleID: bundleID, since: launched) {
                throw HostError.load("the iOS host's app has ended while starting up: \(crash.summary); its console last printed: \(printed)")
            }
            throw HostError.load("the iOS host's app \(Launched.silent) \(Int(Launched.patience)) s of its launch, while starting up, before it named its runtime; ended now. \(stuck.map { "Its main thread was in: \($0). " } ?? "")Its console last printed: \(printed)")
        }
        guard let runtime = try? JSONDecoder().decode(HostRuntime.self, from: Data(first.utf8)) else {
            stop()
            throw HostError.load("the iOS host's app did not start: \(first) \(Launched.tail(errors))")
        }
        if device == nil { pid = runtime.pid }
        let answered = Launched.next(lines, skipped: &said).flatMap { try? JSONDecoder().decode(HostReply.self, from: Data($0.utf8)) }
        if let fault = answered?.fault {
            stop()
            throw fault
        }
        guard let ready = answered, let catalog = ready.catalog else {
            let ended = !alive()
            stop()
            let crash = ended && device == nil ? CrashReport.newest(of: "tide-ios-host", pid: runtime.pid, bundleID: bundleID, since: launched) : nil
            throw HostError.load("the iOS host's app answered no catalog\(crash.map { ", having ended: \($0.summary)" } ?? ""). Its console last printed: \(Launched.console(said, errors))")
        }
        (self.catalog, catalogs) = (catalog, ready.catalogs ?? [catalog])
        (self.runtime, self.send, self.close, self.lines, self.errors, self.alive, self.stop) = (runtime, send, close, lines, errors, alive, stop)
        (self.bundleID, self.launched) = (bundleID, launched)
    }

    /// The app's answer to `command`, which `doing` names in an error: when
    /// the app ends, the crash macOS reported, else what its console last
    /// printed.
    func ask(_ command: HostCommand, doing: String) -> HostReply {
        do { try send((try? JSONEncoder().encode(command)) ?? Data()) } catch { return HostReply(error: "\(error)") }
        var skipped: [String] = []
        guard let answer = Launched.next(lines, skipped: &skipped) else {
            let printed = Launched.console(skipped, errors)
            if alive() {
                return HostReply(error: "the iOS host's app did not answer within \(Int(Launched.patience)) s, in \(doing). Its console last printed: \(printed)")
            }
            let crash = CrashReport.newest(of: "tide-ios-host", pid: runtime.pid, bundleID: bundleID, since: launched)
            return HostReply(error: "the iOS host's app has ended in \(doing): \(crash?.summary ?? "macOS wrote no crash report of it within \(Int(CrashReport.patience)) s"). Its console last printed: \(printed)")
        }
        return (try? JSONDecoder().decode(HostReply.self, from: Data(answer.utf8))) ?? HostReply(error: "the iOS host's app answered no reply: \(answer)")
    }

    /// Ends the app: asked first, by the end of its input, then stopped;
    /// waited for, so a relaunch never meets it.
    func end() {
        close()
        let deadline = Date().addingTimeInterval(2)
        while alive(), Date() < deadline { usleep(10_000) }
        if alive() { stop() }
    }

    /// The app's next line within `patience`. Lines that are no JSON are
    /// `devicectl`'s own, said between the app's: kept in `skipped`.
    private static func next(_ lines: Lines, skipped: inout [String]) -> String? {
        let deadline = Date().addingTimeInterval(patience)
        while let line = lines.next(within: max(0, deadline.timeIntervalSinceNow)) {
            if line.hasPrefix("{") { return line }
            skipped.append(line)
        }
        return nil
    }

    /// The innermost frames of `pid`'s main thread, as `sample` reads them
    /// in a second: `symbol (image) < caller (image)`. Nil when it reads
    /// none.
    static func mainThread(of pid: Int32) -> String? {
        guard let sampled = try? Command.run(["/usr/bin/sample", "\(pid)", "1", "-mayDie"]), sampled.status == 0 else { return nil }
        return heaviest(sampled.output)
    }

    /// The main thread's heaviest path in `sample`'s call graph, innermost
    /// first, its last 5 frames.
    static func heaviest(_ sampled: String) -> String? {
        var frames: [String] = []
        var depth = -1
        var inMain = false
        for line in sampled.split(separator: "\n") {
            if line.contains("Thread_") {
                if inMain { break }
                inMain = line.contains("main-thread")
                continue
            }
            guard inMain, let open = line.range(of: "  (in ") else { continue }
            // Each frame is a count then its symbol, one column deeper than
            // its caller; the first child is the heaviest.
            let text = line[..<open.lowerBound]
            guard let count = text.firstIndex(where: \.isNumber) else { continue }
            let at = text.distance(from: text.startIndex, to: count)
            if at <= depth { break }
            depth = at
            let symbol = text[count...].drop { $0.isNumber }.trimmingCharacters(in: .whitespaces)
            let image = line[open.upperBound...].prefix { $0 != ")" }
            frames.append("\(symbol) (\(image))")
        }
        return frames.isEmpty ? nil : frames.suffix(5).reversed().joined(separator: " < ")
    }

    /// The app launched as `bundleID` since `since` that runs now.
    static func instance(_ bundleID: String, since: Date) -> NSRunningApplication? {
        NSWorkspace.shared.runningApplications.first {
            $0.bundleIdentifier == bundleID && ($0.launchDate ?? .distantFuture) >= since.addingTimeInterval(-1)
        }
    }

    /// The last lines the app's console printed, `devicectl`'s `skipped`
    /// among them, or that it printed none.
    static func console(_ skipped: [String], _ errors: URL) -> String {
        let said = (skipped.suffix(3) + [tail(errors)]).filter { !$0.isEmpty }.joined(separator: " | ")
        return said.isEmpty ? "nothing" : said
    }

    static func tail(_ file: URL) -> String {
        let text = (try? String(contentsOf: file, encoding: .utf8)) ?? ""
        return text.split(separator: "\n").suffix(5).joined(separator: " | ")
    }
}

#endif
