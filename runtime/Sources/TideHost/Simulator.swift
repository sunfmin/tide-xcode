#if os(macOS)
import Foundation
import TideScene

/// An iOS simulator the iOS host's captures draw in, leased from
/// simhangar's pool (`simhangar --help`): booted, trimmed of the services
/// no capture needs, and this process's alone until it is released, so a
/// run only installs and launches the iOS host's app in it. It runs while
/// the Mac's session is locked, where the iOS host's app on the Mac gets no
/// window, and its text grows with the text size (docs/adr/0017-ios-host.md,
/// docs/adr/0074-simulators-from-simhangar.md).
public struct Simulator: Equatable, Sendable {
    public var udid: String
    /// The device class it stands for, as `Variant.platform` names it:
    /// `iPhone`, `iPhone Duo` or `iPad`.
    public var family: String

    public init(udid: String, family: String) {
        self.udid = udid
        self.family = family
    }

    /// A simulator of `family` leased from simhangar to this process: of
    /// the newest iOS runtime's first device type of the family, so every
    /// lease of it draws the same. simhangar makes, boots and trims it, and
    /// waits while its pool holds as many leases as its limit; a lease
    /// this process does not release is freed when it ends.
    public static func leased(_ family: String) throws -> Simulator {
        guard let (runtime, type) = try newest(family, in: Data(try simctl(["list", "-j", "runtimes", "available"]).utf8)) else {
            throw HostError.refused("no iOS simulator runtime with an \(family) is installed: install one in Xcode › Settings › Components, or capture on the iOS host's app on the Mac (`--runtime mac`)")
        }
        Mark(.lease, of: family).say()
        let said = try Command.hangar(["lease", "--device", type, "--runtime", runtime, "--holder", "\(getpid())"])
        return Simulator(udid: try leasedUDID(said, family: family), family: family)
    }

    /// `make`'s host in a simulator of `family` leased for it: the host
    /// releases it as it closes, and this when `make` throws, so a run never
    /// holds a lease no host draws in.
    public static func leased<Host>(_ family: String, _ make: (Simulator) throws -> Host) throws -> Host {
        let simulator = try leased(family)
        do { return try make(simulator) } catch {
            simulator.release()
            throw error
        }
    }

    /// The udid `simhangar lease` answered in `said`; thrown with what it
    /// said when it refused or did not run.
    static func leasedUDID(_ said: Command.Result, family: String) throws -> String {
        struct Answer: Decodable {
            struct Fault: Decodable { var message: String; var fix: String? }
            var udid: String?
            var faults: [Fault]?
        }
        let answer = try? JSONDecoder().decode(Answer.self, from: Data(said.output.utf8))
        if said.status == 0, let udid = answer?.udid { return udid }
        if said.status == 127, answer == nil {
            throw HostError.refused("simhangar, which leases the simulators captures draw in, is not on PATH: brew install sunfmin/tap/simhangar")
        }
        let why = answer?.faults?.map { [$0.message, $0.fix].compactMap { $0 }.joined(separator: ": ") }.joined(separator: "; ")
        throw HostError.load("simhangar leased no \(family) simulator: \(why ?? (said.errors + said.output).trimmingCharacters(in: .whitespacesAndNewlines))")
    }

    /// Gives it back to simhangar's pool, which resets it, keeping the iOS
    /// host's app installed for the next lease. One release a lease: a
    /// release that fails leaves it to the pool, which frees it when this
    /// process ends.
    func release() {
        _ = try? Command.hangar(["release", udid, "--keep-app", Pool.host.bundleIDs[0]])
    }

    /// The newest iOS runtime `simctl list -j runtimes` lists, with the
    /// first device type of `family` it supports: what a lease asks for.
    /// The iPhone Duo's product family is `iPhone` too, and it runs on a
    /// runtime of its own or a newer one: it is the `iPhone Duo` family's
    /// alone.
    static func newest(_ family: String, in listed: Data) throws -> (runtime: String, type: String)? {
        struct Listed: Decodable {
            struct Runtime: Decodable {
                struct DeviceType: Decodable { var identifier: String; var productFamily: String }
                var identifier: String
                var version: String
                var platform: String?
                var supportedDeviceTypes: [DeviceType]?
            }
            var runtimes: [Runtime]
        }
        let runtimes = try JSONDecoder().decode(Listed.self, from: listed).runtimes
            .filter { $0.platform == "iOS" }
            .sorted { $0.version.compare($1.version, options: .numeric) == .orderedDescending }
        for runtime in runtimes {
            let of = { (type: Listed.Runtime.DeviceType) in
                let duo = type.identifier.hasSuffix("iPhone-Duo")
                return family == "iPhone Duo" ? duo : type.productFamily == family && !duo
            }
            if let type = runtime.supportedDeviceTypes?.first(where: of) { return (runtime.identifier, type.identifier) }
        }
        return nil
    }

    /// Installs `app`, unless the one installed under `bundleID` was built
    /// as it was: same `IOSHost.buildKey` in its Info.plist.
    func install(_ app: URL, bundleID: String) throws {
        let key = { (bundle: URL) in NSDictionary(contentsOf: bundle.appendingPathComponent("Info.plist"))?[IOSHost.buildKey] as? String }
        if let installed = try? Command.simulate(["get_app_container", udid, bundleID, "app"]), installed.status == 0,
           let mine = key(app), key(URL(fileURLWithPath: installed.output.trimmingCharacters(in: .whitespacesAndNewlines))) == mine {
            return
        }
        _ = try Simulator.simctl(["install", udid, app.path])
    }

    /// The language every simulator leased is set to.
    static let language = "en"

    /// Launches `bundleID` with `arguments`, ending the one running, its stdio
    /// the pipes in `stdio` and its stderr `errors`; answers its pid on this Mac.
    func launch(_ bundleID: String, _ arguments: [String] = [], stdio: URL, errors: URL) throws -> Int32 {
        var environment = ProcessInfo.processInfo.environment
        environment["SIMCTL_CHILD_" + CommandLoop.stdioVariable] = stdio.path
        let said = try Command.simulate(["launch", "--terminate-running-process", "--stderr=\(errors.path)", udid, bundleID] + arguments, environment: environment)
        // "dev.tidexcode.host: 92204".
        guard said.status == 0, let pid = said.output.split(separator: ":").last.flatMap({ Int32($0.trimmingCharacters(in: .whitespacesAndNewlines)) }) else {
            throw HostError.load("the iOS host's app did not launch in the \(family) simulator \(udid): \(said.output.trimmingCharacters(in: .whitespacesAndNewlines))")
        }
        return pid
    }

    /// `xcrun simctl <arguments>`'s stdout; thrown when it fails.
    static func simctl(_ arguments: [String]) throws -> String {
        let ran = try Command.simulate(arguments, apart: true)
        guard ran.status == 0 else {
            throw HostError.load("`xcrun simctl \(arguments.joined(separator: " "))` failed: \((ran.errors + ran.output).trimmingCharacters(in: .whitespacesAndNewlines))")
        }
        return ran.output
    }
}

/// What `SimulatorHosts` asks of the host it starts in each simulator
/// beside `Hosting`.
@MainActor
public protocol SimulatorHosting: Hosting {
    /// The runtime the simulator's app reported at its launch.
    var runtime: HostRuntime { get }
    /// Builds the prototype again and relaunches the app on it.
    func reload() -> ReloadReport
    /// Ends the app.
    func close()
}

extension IOSHost: SimulatorHosting {}

/// The iOS host in a leased simulator: an `IOSHost` in a simulator of the
/// device class a command asks, so an iPhone variant draws on an iPhone's
/// screen and an iPad variant on an iPad's. It runs one at a time, as a
/// run holds one lease at a time: one that waited for a second while
/// holding the first could wait for another run doing the same
/// (docs/adr/0074-simulators-from-simhangar.md). A command of another
/// class ends the one running, its sessions with it, and starts that
/// class's. It answers the commands the iOS host answers
/// (docs/adr/0017-ios-host.md).
@MainActor
public final class SimulatorHosts: Hosting {
    public let platform = HostPlatform.iOS
    /// Starts the iOS host in a simulator of a device class.
    private let start: (String) throws -> any SimulatorHosting
    /// The one running, and its device class: nil when the last start
    /// failed.
    private var host: (any SimulatorHosting)?
    private var device: String
    /// The sessions open in it.
    private var sessions: Set<String> = []
    private var changed: (@MainActor (ReloadReport) -> Void)?

    public private(set) var catalog: Catalog
    public private(set) var revision: String
    /// The runtime the first simulator reported at its launch.
    public let runtime: HostRuntime

    /// Starts at once the simulator of the first of `variants`, those a run
    /// is to draw, that one draws; with none, the iPad's where `targets`, the
    /// target platforms the project declares, name iPadOS and not iOS, else
    /// the iPhone's.
    public init(targets: Set<String>? = nil, variants: [Variant] = [], _ start: @escaping (String) throws -> any SimulatorHosting) throws {
        self.start = start
        device = variants.first { $0.host == .iOS }?.platform
            ?? (targets.map { $0.contains("iPadOS") && !$0.contains("iOS") } == true ? "iPad" : "iPhone")
        let first = try start(device)
        host = first
        (catalog, revision, runtime) = (first.catalog, first.revision, first.runtime)
    }

    /// The device class `command` draws in: its session's, `opened` the
    /// sessions open in the class `current`, else its variant's, `current`
    /// when it names none or one no simulator draws, which that host refuses.
    static func deviceClass(of command: HostCommand, opened: Set<String>, variants: [Variant], current: String) -> String {
        if let session = command.session, opened.contains(session) { return current }
        let platform = command.drawn(in: variants)?.platform
        return platform.flatMap { Variant.devices[$0]?.host == .iOS ? $0 : nil } ?? current
    }

    public func handle(_ command: HostCommand) -> HostReply {
        if command.command == .reload {
            guard let host else { return HostReply(reload: ReloadReport(revision: revision, buildSeconds: 0, loadMs: 0, sessions: [], error: "no simulator runs the iOS host")) }
            let report = host.reload()
            revision = host.revision
            return HostReply(reload: report)
        }
        let wanted = SimulatorHosts.deviceClass(of: command, opened: sessions, variants: catalog.variants, current: device)
        let host: any SimulatorHosting
        do {
            host = try running(wanted)
        } catch {
            var reply = HostReply(error: "\(error)")
            reply.id = command.id
            return reply
        }
        let reply = host.handle(command)
        if let session = command.session {
            if command.command == .close { sessions.remove(session) } else if reply.error == nil { sessions.insert(session) }
        }
        return reply
    }

    /// The host of `wanted`, started in place of the one running when that
    /// is of another class.
    private func running(_ wanted: String) throws -> any SimulatorHosting {
        if let host, wanted == device { return host }
        host?.close()
        host = nil
        sessions = []
        device = wanted
        let started = try start(wanted)
        host = started
        catalog = started.catalog
        revision = started.revision
        if let changed { started.watch(changed) }
        return started
    }

    public func watch(_ changed: @escaping @MainActor (ReloadReport) -> Void) {
        self.changed = changed
        host?.watch(changed)
    }

    public func language(for variant: Variant) -> String? { host?.language(for: variant) }

    public var stopped: Stop? { host?.stopped }

    /// The simulator's app launched again: its sessions are gone with it.
    public func relaunch() throws {
        try host?.relaunch()
        sessions = []
    }

    /// Ends the app and gives its simulator back.
    public func close() {
        host?.close()
        host = nil
        sessions = []
    }
}
#endif
