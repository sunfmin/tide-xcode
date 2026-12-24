import Foundation
import TideScene
import XCTest

@testable import TideHost

/// The simulators the iOS host's captures draw in (ADR 0017): leased from
/// simhangar, of the newest iOS runtime, the app bundled for them unsigned,
/// and each command routed to its device class's, one at a time (ADR 0074).
@MainActor
final class SimulatorTests: XCTestCase {
    func testASimulatorIsLeasedFromSimhangarOfTheNewestRuntimesDeviceForThisProcessAndReleasedKeepingTheApp() throws {
        let runtimes = #"{"runtimes": [{"identifier": "iOS-27-2", "version": "27.2", "platform": "iOS", "supportedDeviceTypes": [{"identifier": "iPhone-17", "productFamily": "iPhone"}]}]}"#
        var leased: Simulator?
        var asked = ""
        _ = try withStandIn("xcrun", "echo '\(runtimes)'") {
            asked = try withStandIn("simhangar", #"echo "$*" >> "$LOG"; [ "$1" = lease ] && echo '{"udid": "U1", "from": "idle"}'; exit 0"#) {
                leased = try Simulator.leased("iPhone")
                XCTAssertThrowsError(try Simulator.leased("iPhone") { _ -> Int in throw HostError.refused("no build") }) { error in
                    XCTAssertEqual("\(error)", "\(HostError.refused("no build"))")
                }
            }
        }
        XCTAssertEqual(leased, Simulator(udid: "U1", family: "iPhone"))
        let lease = "lease --device iPhone-17 --runtime iOS-27-2 --holder \(getpid())"
        XCTAssertEqual(asked.split(separator: "\n").map(String.init), [lease, lease, "release U1 --keep-app dev.tidexcode.host"],
                       "a host that does not start gives its simulator back, the iOS host's app kept for the next lease")
    }

    func testALeaseSimhangarRefusesSaysWhyAndHowToFixIt() {
        func refusal(_ status: Int32, _ output: String, errors: String = "") -> String {
            do { return "leased " + (try Simulator.leasedUDID(Command.Result(status: status, output: output, seconds: 0, errors: errors), family: "iPad")) } catch { return "\(error)" }
        }
        XCTAssertEqual(refusal(0, #"{"udid": "U2", "from": "new"}"#), "leased U2")
        let said = refusal(4, #"{"error": "no simulator", "faults": [{"code": "no_simulator", "message": "no iOS runtime 26.0", "fix": "xcodebuild -downloadPlatform iOS"}]}"#)
        XCTAssertTrue(said.contains("simhangar leased no iPad simulator: no iOS runtime 26.0: xcodebuild -downloadPlatform iOS"), said)
        XCTAssertTrue(refusal(127, "", errors: "env: simhangar: No such file or directory").contains("brew install sunfmin/tap/simhangar"))
        XCTAssertTrue(refusal(1, "", errors: "killed").contains("simhangar leased no iPad simulator: killed"))
    }

    func testANewSimulatorIsMadeOfTheNewestIOSRuntimeAndItsFirstDeviceOfTheFamily() throws {
        let listed = Data("""
            {"runtimes": [
              {"identifier": "iOS-26-0", "version": "26.0", "platform": "iOS", "supportedDeviceTypes": [{"identifier": "iPhone-16", "productFamily": "iPhone"}]},
              {"identifier": "iOS-27-2", "version": "27.2", "platform": "iOS", "supportedDeviceTypes": [
                {"identifier": "iPhone-18-Pro", "productFamily": "iPhone"}, {"identifier": "iPad-Air", "productFamily": "iPad"}]},
              {"identifier": "watchOS-12-0", "version": "12.0", "platform": "watchOS", "supportedDeviceTypes": [{"identifier": "Watch", "productFamily": "Apple Watch"}]},
              {"identifier": "iOS-27-10", "version": "27.10", "platform": "iOS", "supportedDeviceTypes": [
                {"identifier": "com.apple.CoreSimulator.SimDeviceType.iPhone-Duo", "productFamily": "iPhone"}, {"identifier": "iPhone-19", "productFamily": "iPhone"}]},
              {"identifier": "iOS-27-2-iPhone19-4", "version": "27.2", "platform": "iOS", "supportedDeviceTypes": [
                {"identifier": "com.apple.CoreSimulator.SimDeviceType.iPhone-Duo", "productFamily": "iPhone"}]}
            ]}
            """.utf8)
        let iPhone = try XCTUnwrap(Simulator.newest("iPhone", in: listed))
        XCTAssertEqual(iPhone.runtime, "iOS-27-10", "27.10 is newer than 27.2")
        XCTAssertEqual(iPhone.type, "iPhone-19", "an iPhone is never the Duo, whose product family is iPhone too")
        let duo = try XCTUnwrap(Simulator.newest("iPhone Duo", in: listed))
        XCTAssertEqual([duo.runtime, duo.type], ["iOS-27-10", "com.apple.CoreSimulator.SimDeviceType.iPhone-Duo"], "the Duo's own type, on the newest runtime that has it")
        XCTAssertEqual(try Simulator.newest("iPhone Duo", in: Data(#"{"runtimes": [{"identifier": "iOS-27-2", "version": "27.2", "platform": "iOS", "supportedDeviceTypes": [{"identifier": "iPhone-18-Pro", "productFamily": "iPhone"}]}]}"#.utf8))?.type, nil,
                       "a runtime with no Duo makes none")
        let iPad = try XCTUnwrap(Simulator.newest("iPad", in: listed))
        XCTAssertEqual([iPad.runtime, iPad.type], ["iOS-27-2", "iPad-Air"], "the newest runtime that has an iPad")
        XCTAssertNil(try Simulator.newest("Apple TV", in: listed))
    }

    func testTheSimulatorsAppIsTheBundleItselfUnsignedForTheSimulatorNamingWhatItWasBuiltFrom() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent("tide-sim-bundle-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: directory) }
        let built = directory.appendingPathComponent("built")
        try FileManager.default.createDirectory(at: built.appendingPathComponent("Tasks_Tasks.bundle"), withIntermediateDirectories: true)
        let library = built.appendingPathComponent("libTasksScenes.dylib"), executable = built.appendingPathComponent("tide-ios-host")
        try Data("lib".utf8).write(to: library)
        try Data("exe".utf8).write(to: executable)
        let app = directory.appendingPathComponent("app")
        let bundle = try IOSHost.bundle(library, executable, bundleID: "dev.tidexcode.host", revision: "r1", build: "r1 d1", in: app)
        XCTAssertEqual(bundle.app.standardizedFileURL.path, app.appendingPathComponent("TideHost.app").path, "no Mac wrapper around it")
        let info = try XCTUnwrap(NSDictionary(contentsOf: bundle.app.appendingPathComponent("Info.plist")))
        XCTAssertEqual(info["CFBundleSupportedPlatforms"] as? [String], ["iPhoneSimulator"])
        XCTAssertEqual(info[IOSHost.buildKey] as? String, "r1 d1")
        XCTAssertEqual(info["TideRevision"] as? String, "r1")
        for file in ["tide-ios-host", "Frameworks/libTasksScenes.dylib", "Tasks_Tasks.bundle"] {
            XCTAssertTrue(FileManager.default.fileExists(atPath: bundle.app.appendingPathComponent(file).path), file)
        }
        let mac = try IOSHost.bundle(library, executable, bundleID: "dev.tidexcode.host", revision: "r1", in: directory.appendingPathComponent("mac"))
        XCTAssertEqual(Launched.process(of: bundle.app), "tide-ios-host")
        let renamed = try IOSHost.bundle(library, executable, named: "tide-ios-host.a1b2c3", bundleID: "dev.tidexcode.host", revision: "r1", in: directory.appendingPathComponent("renamed"))
        try FileManager.default.createSymbolicLink(atPath: directory.appendingPathComponent("renamed/TideHost.app/WrappedBundle").path, withDestinationPath: "Wrapper/TideHost.app")
        XCTAssertEqual(Launched.process(of: directory.appendingPathComponent("renamed/TideHost.app")), "tide-ios-host.a1b2c3", "a crash's report is looked for under the name the app runs as")
        XCTAssertTrue(FileManager.default.fileExists(atPath: renamed.app.appendingPathComponent("tide-ios-host.a1b2c3").path))
        XCTAssertEqual(mac.app.path, directory.appendingPathComponent("mac/TideHost.app/Wrapper/TideHost.app").path)
        XCTAssertNil(NSDictionary(contentsOf: mac.app.appendingPathComponent("Info.plist"))?[IOSHost.buildKey], "on the Mac it is built anew each launch")
    }

    /// Two apps of one package at one revision are told apart by all that
    /// makes their libraries differ, so neither is kept for the other.
    func testAnAppIsNamedByItsProductPackageAndBuildArgumentsButNotItsScratchPath() {
        func name(_ product: String = "PushScenes", at path: String = "/p/app", building arguments: [String] = []) -> String {
            let package = URL(fileURLWithPath: path)
            let library = Builder(package: package, product: product, arguments: IOSHost.iOSScratch(arguments, package, kind: "ios-simulator"), forSimulator: true)
            return IOSHost.buildName(library, revision: "r1", app: "d1")
        }
        XCTAssertEqual(name(), name(), "the same product twice: not installed again")
        XCTAssertEqual(name(), name(building: ["--scratch-path", "/s"]), "where it is built changes nothing in it")
        XCTAssertNotEqual(name(), name("ConsentScenes"), "another product")
        XCTAssertNotEqual(name(), name(building: ["-Xswiftc", "-DFREE"]), "another edition")
        XCTAssertNotEqual(name(), name(at: "/q/app"), "another place: its path dependencies are others")
    }

    func testAnIPadVariantDrawsInAnIPadAndASessionStaysWhereItOpened() {
        let variants = [Variant("iphone-light", platform: "iPhone", width: 393, height: 852),
                        Variant("ipad-dark", platform: "iPad", width: 820, height: 1180, dark: true)]
        func device(_ command: HostCommand, opened: Set<String> = [], current: String = "iPhone") -> String {
            SimulatorHosts.deviceClass(of: command, opened: opened, variants: variants, current: current)
        }
        XCTAssertEqual(device(HostCommand(.open, session: "a", scenario: "s", variant: "ipad-dark")), "iPad")
        XCTAssertEqual(device(HostCommand(.open, session: "a", scenario: "s", variant: "iphone-light")), "iPhone")
        var store = HostCommand(.open, session: "b", scenario: "s")
        store.store = Variant("ipad-13", platform: "iPad", width: 1032, height: 1376)
        XCTAssertEqual(device(store), "iPad", "a store screenshot's display")
        XCTAssertEqual(device(HostCommand(.capture, session: "a", path: "/x.png"), opened: ["a"], current: "iPad"), "iPad")
        XCTAssertEqual(device(HostCommand(.catalog)), "iPhone", "what names no variant asks the one running")
        XCTAssertEqual(device(HostCommand(.catalog), current: "iPad"), "iPad")
        store.store = Variant("mac", platform: "Mac", width: 900, height: 600)
        XCTAssertEqual(device(store), "iPhone", "no simulator is a Mac's: the one running refuses it")
    }

    /// A host of one simulator that draws nothing: what each was asked, and
    /// a refusal of the scenario `broken`
    /// and, as every host's, of a session it does not hold.
    private final class StillHost: SimulatorHosting {
        let platform = HostPlatform.iOS, revision = "r1", runtime = HostRuntime.current
        let catalog = try! JSONDecoder().decode(Catalog.self, from: Data("""
            {"abi": 2, "prototype": "P", "screens": [], "scenarios": [], "variants": \(String(decoding: try! JSONEncoder().encode([
                Variant("iphone", platform: "iPhone", width: 393, height: 852), Variant("ipad", platform: "iPad", width: 820, height: 1180),
            ]), as: UTF8.self))}
            """.utf8))
        let device: String
        var asked: [HostCommand.Name] = []
        private var open: Set<String> = []
        init(_ device: String) { self.device = device }
        func handle(_ command: HostCommand) -> HostReply {
            asked.append(command.command)
            guard let session = command.session else { return HostReply() }
            if command.command == .open, command.scenario != "broken" { open.insert(session) }
            guard open.contains(session) else { return HostReply(error: "refused") }
            if command.command == .close { open.remove(session) }
            return HostReply()
        }
        func reload() -> ReloadReport {
            ReloadReport(revision: "r2", buildSeconds: 2, loadMs: 1, sessions: [.init(session: device, kept: true)],
                         error: device == "iPhone" ? "the iPhone's does not build" : nil)
        }
        /// What its watcher was given, why it stopped until it is launched
        /// again, and whether it was closed.
        var watched: (@MainActor (ReloadReport) -> Void)?
        var stopped: Stop?
        var closed = false
        func watch(_ changed: @escaping @MainActor (ReloadReport) -> Void) { watched = changed }
        func relaunch() throws { stopped = nil }
        func close() { closed = true }
    }

    /// One simulator's host runs at a time, as a run holds one lease at a
    /// time (docs/adr/0074-simulators-from-simhangar.md): another class's
    /// command ends it, its sessions with it.
    func testOneSimulatorRunsAtATimeAndAnotherClassEndsTheOneRunning() throws {
        var started: [StillHost] = []
        let hosts = try SimulatorHosts { device in
            let host = StillHost(device)
            started.append(host)
            return host
        }
        var reported: [String] = []
        hosts.watch { reported.append($0.sessions.map(\.session).joined()) }
        _ = hosts.handle(HostCommand(.open, session: "a", scenario: "s", variant: "ipad"))
        XCTAssertEqual(started.map(\.device), ["iPhone", "iPad"])
        XCTAssertTrue(started[0].closed, "the iPhone's ended before the iPad's started")
        XCTAssertFalse(started[1].closed)
        started[1].watched?(started[1].reload())
        XCTAssertEqual(reported, ["iPad"], "the watcher reaches the one started after it")
        _ = hosts.handle(HostCommand(.inspect, session: "a"))
        XCTAssertEqual(started[1].asked, [.open, .inspect], "a session stays where it opened")
        _ = hosts.handle(HostCommand(.open, session: "b", scenario: "s", variant: "iphone"))
        XCTAssertEqual(started.map(\.device), ["iPhone", "iPad", "iPhone"])
        XCTAssertTrue(started[1].closed)
        _ = hosts.handle(HostCommand(.inspect, session: "a"))
        XCTAssertEqual(started[2].asked, [.open, .inspect], "a's went with the iPad's: the one running refuses it")
        XCTAssertNil(hosts.stopped)
        started[2].stopped = .ended(nil)
        XCTAssertEqual(hosts.stopped, .ended(nil))
        try hosts.relaunch()
        XCTAssertNil(hosts.stopped)
        _ = hosts.handle(HostCommand(.inspect, session: "b"))
        XCTAssertEqual(started.count, 3, "a session gone with the app names no class")
        let reload = try XCTUnwrap(hosts.handle(HostCommand(.reload)).reload)
        XCTAssertEqual(reload.sessions.map(\.session), ["iPhone"], "the one running reloads")
        hosts.close()
        XCTAssertTrue(started.allSatisfy(\.closed), "each app ends")
    }

    func testAClassThatDoesNotStartAnswersItsCommandAndTheNextStartsIt() throws {
        var started: [StillHost] = []
        var refused = true
        let hosts = try SimulatorHosts { device in
            if device == "iPad", refused { throw HostError.refused("no iPad") }
            let host = StillHost(device)
            started.append(host)
            return host
        }
        var open = HostCommand(.open, session: "a", scenario: "s", variant: "ipad")
        open.id = 7
        let failed = hosts.handle(open)
        XCTAssertEqual(failed.id, 7, "the refusal answers its command")
        XCTAssertTrue(failed.error?.contains("no iPad") == true, "\(failed)")
        XCTAssertTrue(started[0].closed, "no lease is held while another waits")
        XCTAssertNotNil(hosts.handle(HostCommand(.reload)).reload?.error, "none runs to reload")
        refused = false
        XCTAssertNotNil(hosts.handle(HostCommand(.open, session: "a", scenario: "broken", variant: "ipad")).error)
        _ = hosts.handle(HostCommand(.inspect, session: "a"))
        XCTAssertEqual(started.map(\.device), ["iPhone", "iPad"])
        XCTAssertEqual(started[1].asked, [.open, .inspect], "an open refused keeps no session")
    }

    func testOnlyTheSimulatorsOfTheTargetsStart() throws {
        func started(_ targets: Set<String>, _ variants: [String], given: [Variant] = []) throws -> [String] {
            var started: [String] = []
            let hosts = try SimulatorHosts(targets: targets, variants: given) { device in
                started.append(device)
                return StillHost(device)
            }
            XCTAssertEqual(hosts.catalog.prototype, "P")
            _ = hosts.handle(HostCommand(.catalog))
            for variant in variants { _ = hosts.handle(HostCommand(.open, session: variant, scenario: "s", variant: variant)) }
            return started
        }
        XCTAssertEqual(try started(["iPadOS", "macOS"], ["ipad"]), ["iPad"])
        XCTAssertEqual(try started(["iOS", "iPadOS"], ["iphone", "ipad"]), ["iPhone", "iPad"])
        XCTAssertEqual(try started(["iOS", "macOS"], ["iphone"]), ["iPhone"])
        let iPad = [Variant("mac", platform: "Mac", width: 800, height: 600), Variant("ipad", platform: "iPad", width: 820, height: 1180)]
        XCTAssertEqual(try started(["iOS", "iPadOS"], ["ipad"], given: iPad), ["iPad"], "a run of the iPad's variants alone leases no iPhone")
    }

    func testOnlyCapturesDrawInTheSimulatorUnlessAsked() {
        XCTAssertTrue(IOSHost.inSimulator("captures", asked: nil))
        for verb in ["serve", "replay", "measure", "screenshots"] { XCTAssertFalse(IOSHost.inSimulator(verb, asked: nil), verb) }
        XCTAssertFalse(IOSHost.inSimulator("captures", asked: "mac"))
        XCTAssertTrue(IOSHost.inSimulator("serve", asked: "simulator"))
    }

    func testOnlySimulateDrivesASimulatorAndRunStillRefusesIt() {
        XCTAssertThrowsError(try Command.run(["xcrun", "simctl", "list"])) { error in
            XCTAssertTrue("\(error)".contains("would use a simulator (simctl)"))
        }
        let before = Command.ran.count
        _ = try? Command.simulate(["help"])
        XCTAssertEqual(Command.ran.dropFirst(before).first, ["xcrun", "simctl", "help"])
    }

    /// Runs `body` with `xcrun` on PATH the shell script `script` (which
    /// may append to `$LOG`), and answers what it logged; PATH is restored.
    func withXcrun(_ script: String, _ body: () throws -> Void) throws -> String { try withStandIn("xcrun", script, body) }

    /// `body` run with `program` on PATH the shell `script`, `$LOG` a file
    /// it may write; answers what it wrote there.
    func withStandIn(_ program: String, _ script: String, _ body: () throws -> Void) throws -> String {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent("tide-sim-xcrun-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: directory) }
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let log = directory.appendingPathComponent("log")
        let xcrun = directory.appendingPathComponent(program)
        try "#!/bin/sh\nLOG='\(log.path)'\n\(script)\n".write(to: xcrun, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: xcrun.path)
        let path = ProcessInfo.processInfo.environment["PATH"] ?? "/usr/bin:/bin"
        setenv("PATH", "\(directory.path):\(path)", 1)
        defer { setenv("PATH", path, 1) }
        try body()
        return (try? String(contentsOf: log, encoding: .utf8)) ?? ""
    }

    func testTheInstalledAppIsKeptWhenBuiltAsTheNewOneAndReplacedWhenNot() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent("tide-sim-install-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: directory) }
        func app(_ name: String, build: String) throws -> URL {
            let app = directory.appendingPathComponent(name)
            try FileManager.default.createDirectory(at: app, withIntermediateDirectories: true)
            XCTAssertTrue(NSDictionary(dictionary: [IOSHost.buildKey: build]).write(to: app.appendingPathComponent("Info.plist"), atomically: true))
            return app
        }
        let new = try app("new.app", build: "r2 d2")
        let installed = try app("installed.app", build: "r2 d2")
        let script = """
            case "$2" in
              get_app_container) echo '\(installed.path)';;
              install) echo "install $3 $4" >> "$LOG";;
            esac
            """
        let simulator = Simulator(udid: "U", family: "iPhone")
        XCTAssertEqual(try withXcrun(script) { try simulator.install(new, bundleID: "dev.tidexcode.host") }, "", "built as it was: kept")
        _ = try app("installed.app", build: "r1 d1")
        XCTAssertEqual(try withXcrun(script) { try simulator.install(new, bundleID: "dev.tidexcode.host") }, "install U \(new.path)\n")
    }

    func testInASimulatorTheIOSHostNeedsNoSessionOnTheConsoleAndAsksXcrunForTheSimulatorsSDK() throws {
        let scratch = FileManager.default.temporaryDirectory.appendingPathComponent("tide-sim-init-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: scratch) }
        let before = Command.ran.count
        _ = try withXcrun("echo /sdk") {
            // No package there: it stops at the package's digest, after the SDK.
            XCTAssertThrowsError(try IOSHost(package: scratch.appendingPathComponent("none"), product: "TasksScenes", scratch: scratch,
                                             simulator: Simulator(udid: "U", family: "iPhone"), environment: [:])) { error in
                XCTAssertFalse("\(error)".contains("would use a simulator"), "\(error)")
            }
        }
        XCTAssertEqual(Array(Command.ran.dropFirst(before)), ["--show-sdk-version", "--show-sdk-path"].map { ["xcrun", "--sdk", "iphonesimulator", $0] },
                       "no signing, and the console's session is not read")
    }

    func testASimulatorsAppReadsThePipeStdinAndWritesItsStdoutToThePipeStdout() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent("tide-sim-stdio-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: directory) }
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try Data("{\"command\":\"catalog\"}\n".utf8).write(to: directory.appendingPathComponent("stdin"))
        try Data().write(to: directory.appendingPathComponent("stdout"))
        XCTAssertNil(CommandLoop.simulatorStdio(), "no pipes named: none")
        fflush(stdout)
        let saved = dup(STDOUT_FILENO)
        setenv(CommandLoop.stdioVariable, directory.path, 1)
        let input = CommandLoop.simulatorStdio()
        _ = "said".withCString { write(STDOUT_FILENO, $0, 4) }
        dup2(saved, STDOUT_FILENO)
        close(saved)
        unsetenv(CommandLoop.stdioVariable)
        let read = try XCTUnwrap(input, "the pipes opened").readDataToEndOfFile()
        XCTAssertEqual(String(decoding: read, as: UTF8.self), "{\"command\":\"catalog\"}\n")
        XCTAssertEqual(try String(contentsOf: directory.appendingPathComponent("stdout"), encoding: .utf8), "said")
    }

    /// `tide-host` refuses `--runtime` but with `--platform iOS` and no
    /// `--device`, before it loads anything.
    func testTheRuntimeIsPickedOnlyForTheIOSHostOnThisMac() throws {
        let binary = Bundle(for: HostTests.self).bundleURL.deletingLastPathComponent().appendingPathComponent("tide-host")
        for platform in [["--platform", "macOS"], ["--platform", "iOS", "--device", "00008110-000A"]] {
            let process = Process()
            process.executableURL = binary
            process.arguments = ["export", "--package", "/nonexistent"] + platform + ["--runtime", "simulator"]
            let stdout = Pipe()
            process.standardOutput = stdout
            process.standardError = FileHandle.nullDevice
            try process.run()
            let said = String(decoding: stdout.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
            process.waitUntilExit()
            XCTAssertTrue(said.contains("--runtime picks where the iOS host's app runs on this Mac"), "\(platform): \(said)")
        }
    }

    /// Skips a test that leases simulators unless it is opted in to
    /// and `xcrun` is the system's.
    private func optIn() throws {
        guard ProcessInfo.processInfo.environment["TIDE_SIMULATOR_TESTS"] == "1" else {
            throw XCTSkip("leases simulators: TIDE_SIMULATOR_TESTS=1 runs it")
        }
        guard !(ProcessInfo.processInfo.environment["PATH"] ?? "").contains("tide-host-standins") else {
            throw XCTSkip("HostTests stood in for xcrun: run it alone, TIDE_SIMULATOR_TESTS=1 swift test --filter SimulatorTests")
        }
    }

    /// The fill of the row that holds item `id`: the smallest container
    /// around it, as its check stands beside it in the row.
    private static func rowFill(_ id: String, in elements: [Element]) throws -> String? {
        let item = try XCTUnwrap(elements.first { $0.id == id }, "\(elements)").frame
        return try XCTUnwrap(elements.filter {
            $0.role == "container" && $0.frame[0] <= item[0] && $0.frame[1] <= item[1]
                && $0.frame[0] + $0.frame[2] >= item[0] + item[2] && $0.frame[1] + $0.frame[3] >= item[1] + item[3]
        }.min { $0.frame[2] * $0.frame[3] < $1.frame[2] * $1.frame[3] }, "\(elements)").background
    }

    /// The iOS host of `package`'s Tasks in leased simulators, built under
    /// `scratch`.
    private func leased(_ package: URL, _ scratch: URL, product: String = "TasksScenes") throws -> SimulatorHosts {
        try SimulatorHosts { device in
            try Simulator.leased(device) { simulator in
                try IOSHost(package: package, product: product, scratch: scratch.appendingPathComponent(device), simulator: simulator)
            }
        }
    }

    /// The whole path, in leased simulators: opt in with
    /// `TIDE_SIMULATOR_TESTS=1`, as it boots them on a Mac with an iOS
    /// simulator runtime installed (the gate's tests drive none, ADR 0002),
    /// alone: after `HostTests` the process's `xcrun` refuses simulators.
    /// On a factorium host, hold the resource `simhangar` while it runs.
    func testCapturesInLeasedSimulatorsGrowTheTextAndNameTheirRuntime() throws {
        try optIn()
        let scratch = FileManager.default.temporaryDirectory.appendingPathComponent("tide-sim-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: scratch) }
        let hosts = try leased(HostTests.package, scratch)
        defer { hosts.close() }
        let manifest = try Captures.write(hosts, to: scratch.appendingPathComponent("out"), targets: ["iOS", "iPadOS"])
        XCTAssertEqual(manifest.uncovered, [], "text grows in a simulator: iphone-xxl is drawn")
        let drawn = Dictionary(manifest.captures.map { ($0.scenario + "/" + $0.variant, $0) }) { a, _ in a }
        let base = try XCTUnwrap(drawn["list-loaded/iphone-light"]), large = try XCTUnwrap(drawn["list-loaded/iphone-xxl"])
        XCTAssertNotEqual(base.sha256, large.sha256)
        XCTAssertEqual(base.runtime?.simulator, true)
        XCTAssertEqual(drawn["compose/iphone-light"]?.elements.filter(\.heading).map(\.id), ["navigation-title"], "drawn in its Form, outside the bar")
        XCTAssertEqual(base.runtime?.idiom, "phone")
        XCTAssertEqual(drawn["list-loaded/ipad-light"]?.runtime?.idiom, "pad", "an iPad variant draws in the iPad's simulator")
        // A sheet takes the variant's locale and text size with nothing
        // passed into it, as on a device: a 2026-12-14 trial saw it at Large.
        func row(_ capture: Capture?) -> [Element] { capture?.elements.filter { $0.role == "text" && !$0.heading } ?? [] }
        let es = Variant("iphone-es-ax3", platform: "iPhone", width: 393, height: 852, textSize: "accessibility3", locale: "es_ES")
        let sheet = row(drawn["compose/iphone-light"])
        let sheetES = row(try Captures.capture(hosts, "compose", store: es, to: scratch.appendingPathComponent("es.png").path))
        // iOS (27.2) reads a Form's `LabeledContent` made with a `label:`
        // closure, as this row is, as two elements, its label, then its
        // value; only one made with a title, `LabeledContent("Due") { … }`,
        // is read whole, "Due, January". A value alone in its row starts
        // with a capital in an app linked with the iOS 27 SDK.
        XCTAssertEqual([sheet, sheetES].map { $0.map(\.label) }, [["Due", "January"], ["Vence", "Enero"]])
        let due = try XCTUnwrap(sheet.first { $0.id == "compose.due" }), dueES = try XCTUnwrap(sheetES.first { $0.id == "compose.due" })
        XCTAssertGreaterThan(dueES.frame[3], due.frame[3] * 1.5, "the sheet's due month at accessibility3: \(dueES.frame) against \(due.frame)")
    }

    /// iPhone Duo's inner display is drawn unfolded, on the inner display
    /// itself, and its outer one folded: the app's simulator is unfolded and
    /// folded through SpringBoard as each asks, in either order, and neither
    /// capture says it is a window on a screen not its own
    /// (docs/adr/0071-iphone-duo-unfolds-in-its-simulator.md). Opt in as the
    /// tests above.
    func testAnIPhoneDuoIsUnfoldedForItsInnerDisplayAndFoldedForItsOuter() throws {
        try optIn()
        let scratch = FileManager.default.temporaryDirectory.appendingPathComponent("tide-sim-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: scratch) }
        let hosts = try leased(HostTests.package, scratch)
        defer { hosts.close() }
        let inner = Variant("iphone-duo-inner-light", platform: "iPhone Duo", width: 669, height: 951)
        let outer = Variant("iphone-duo-outer-light", platform: "iPhone Duo", width: 466, height: 678)
        for (n, variant) in [inner, outer, inner].enumerated() {
            let capture = try Captures.capture(hosts, "list-loaded", store: variant, to: scratch.appendingPathComponent("\(n).png").path)
            let elsewhere = capture.approximations.filter { $0.contains("not unfolded") || $0.contains("the window is the variant's size") }
            XCTAssertEqual(elsewhere, [], "\(n) \(variant.id)")
        }
    }

    /// The starter's flow on iPhone Duo, in one session: unfolded, an item
    /// opened and the list scrolled to a row far down; folded, then
    /// unfolded again, through SpringBoard. Each capture is drawn on the
    /// display it names, shows the opened item, and where the list shows,
    /// that row where it was. `TIDE_KEEP_FRAMES=<dir>` keeps the captures.
    /// Opt in as the tests above.
    func testTheStartersFlowFoldsAndUnfoldsAnIPhoneDuoKeepingTheOpenedItemAndTheScrollPlace() throws {
        try optIn()
        let starter = IOSHost.runtimePackage.deletingLastPathComponent().appendingPathComponent("templates/app")
        let copy = try IOSHostTests.copy(of: starter)
        defer { try? FileManager.default.removeItem(at: IOSHostTests.scratch) }
        let out = URL(fileURLWithPath: ProcessInfo.processInfo.environment["TIDE_KEEP_FRAMES"] ?? IOSHostTests.scratch.appendingPathComponent("frames").path)
        try FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)
        let scratch = IOSHostTests.scratch.appendingPathComponent("sim")
        let hosts = try SimulatorHosts { device in
            try Simulator.leased(device) { simulator in
                try IOSHost(package: copy, product: "TideStarterScenes", scratch: scratch.appendingPathComponent(device), simulator: simulator)
            }
        }
        defer { hosts.close() }
        // The inner display upright, where the split view stands its list
        // beside the item; on its side, 669 × 951, it lays the list over
        // the item, and opening one hides it (docs/adr/0073-a-session-folds.md).
        let inner = Variant("iphone-duo-inner-light", platform: "iPhone Duo", width: 951, height: 669)
        let outer = Variant("iphone-duo-outer-light", platform: "iPhone Duo", width: 466, height: 678)
        func ok(_ command: HostCommand) throws -> HostReply {
            let reply = hosts.handle(command)
            if let error = reply.error { XCTFail("\(command.command): \(error)"); throw HostError.refused(error) }
            return reply
        }
        func fold(to variant: Variant) throws {
            var command = HostCommand(.variant, session: "duo")
            command.store = variant
            _ = try ok(command)
        }
        func capture(_ name: String) throws -> Capture {
            try XCTUnwrap(try ok(HostCommand(.capture, session: "duo", path: out.appendingPathComponent("\(name).png").path)).capture)
        }
        var open = HostCommand(.open, session: "duo", scenario: "list-many", finished: true)
        open.store = inner
        _ = try ok(open)
        defer { _ = hosts.handle(HostCommand(.close, session: "duo")) }
        _ = try ok(HostCommand(.send, session: "duo", action: .object(["open": .object(["id": .string("item-third")])])))
        _ = try ok(HostCommand(.scroll, session: "duo", target: "item-20"))
        let unfolded = try capture("1-unfolded")
        try fold(to: outer)
        let folded = try capture("2-folded")
        try fold(to: inner)
        let again = try capture("3-unfolded-again")
        let title = "Buy oat milk, eggs and coffee beans"
        for (capture, variant) in [(unfolded, inner), (folded, outer), (again, inner)] {
            let said = "\(capture.path): \(capture.elements.map(\.id))"
            XCTAssertEqual([capture.width, capture.height], [Int(variant.width) * 2, Int(variant.height) * 2], said)
            XCTAssertEqual(capture.screen, "detail", said)
            XCTAssertEqual(capture.elements.first { $0.id == "detail.title" }?.text, title, said)
            XCTAssertEqual(capture.approximations.filter { $0.contains("not unfolded") || $0.contains("the window is the variant's size") }, [], said)
        }
        let row = { (capture: Capture) in capture.elements.first { $0.id == "item-20" }?.frame }
        XCTAssertNotNil(row(unfolded), "the list beside the item shows the row scrolled to")
        XCTAssertEqual(row(again), row(unfolded), "the list's scroll place, unfolded again")
        XCTAssertNil(unfolded.elements.first { $0.id == "item-third" }, "scrolled past the opened row")
        print("duo flow captures: \(out.path)")
    }

    /// A view that scrolls to the opened row as it appears does so beside
    /// the inspector the same state opens, in every capture: UIKit lays the
    /// two out together, and a layout the host forced before it took the
    /// scroll at the window's whole width, where the rows need none. Opt in
    /// as the tests above.
    func testARowScrolledToAsItsViewAppearsShowsBesideTheInspectorInEveryCapture() throws {
        try optIn()
        let starter = IOSHost.runtimePackage.deletingLastPathComponent().appendingPathComponent("templates/app")
        let copy = try IOSHostTests.copy(of: starter)
        defer { try? FileManager.default.removeItem(at: IOSHostTests.scratch) }
        let screens = copy.appendingPathComponent("Sources/TideStarterApp/Screens.swift")
        let text = try String(contentsOf: screens, encoding: .utf8)
        let split = "NavigationSplitView(columnVisibility: $columns) { sidebar } detail: { pane }\n            .navigationSplitViewStyle(.balanced)"
        XCTAssertTrue(text.contains(split))
        // Ten rows: 500 pt tall at the window's width, 2000 beside the inspector.
        try text.replacingOccurrences(of: split, with: """
        NavigationStack {
                    GeometryReader { room in
                        ScrollViewReader { proxy in
                            ScrollView {
                                VStack(spacing: 0) {
                                    ForEach(0..<10) { row in
                                        Text(verbatim: "Row \\(row)").frame(height: room.size.width > 700 ? 50 : 200).semantic("row-\\(row)")
                                    }
                                }
                            }
                            .onChange(of: opened?.id, initial: true) { proxy.scrollTo("row-9") }
                        }
                    }
                }
                .inspector(isPresented: .constant(opened != nil)) { Text(verbatim: "Opened").inspectorColumnWidth(380) }
        """).write(to: screens, atomically: true, encoding: .utf8)
        let scratch = IOSHostTests.scratch.appendingPathComponent("sim")
        let hosts = try SimulatorHosts { device in
            try Simulator.leased(device) { simulator in
                try IOSHost(package: copy, product: "TideStarterScenes", scratch: scratch.appendingPathComponent(device), simulator: simulator)
            }
        }
        defer { hosts.close() }
        let inner = Variant("iphone-duo-inner-light", platform: "iPhone Duo", width: 951, height: 669)
        let shown = try (0..<24).map { n in
            try Captures.capture(hosts, "detail", store: inner, to: scratch.appendingPathComponent("\(n).png").path).elements.contains { $0.id == "row-9" }
        }
        XCTAssertEqual(shown, Array(repeating: true, count: 24), "each capture shows the row scrolled to")
    }

    /// The title the bar draws is the `navigation-title`, a heading, on
    /// iPhone Duo as on an iPhone: folded, the starter's list's large title
    /// stands in the bar, as text with no header trait (iOS 27.2), and no
    /// rule must take it for content text (a 2026-12-19 QA trial). Opt in as the
    /// tests above.
    func testTheStartersListTitleIsTheNavigationTitleOnIPhoneDuoAsOnAnIPhone() throws {
        try optIn()
        let starter = IOSHost.runtimePackage.deletingLastPathComponent().appendingPathComponent("templates/app")
        let copy = try IOSHostTests.copy(of: starter)
        defer { try? FileManager.default.removeItem(at: IOSHostTests.scratch) }
        let scratch = IOSHostTests.scratch.appendingPathComponent("sim")
        let hosts = try SimulatorHosts { device in
            try Simulator.leased(device) { simulator in
                try IOSHost(package: copy, product: "TideStarterScenes", scratch: scratch.appendingPathComponent(device), simulator: simulator)
            }
        }
        defer { hosts.close() }
        for variant in [
            Variant("iphone-duo-outer-light", platform: "iPhone Duo", width: 466, height: 678),
            Variant("iphone-duo-inner-light", platform: "iPhone Duo", width: 951, height: 669),
            Variant("iphone-light", platform: "iPhone", width: 393, height: 852),
        ] {
            let capture = try Captures.capture(hosts, "list-loaded", store: variant, to: scratch.appendingPathComponent("\(variant.id).png").path)
            let said = "\(variant.id): \(capture.elements.filter { $0.role == "text" }.map { "\($0.id ?? "") \($0.text ?? "") \($0.heading) \($0.frame)" })"
            let titles = capture.elements.filter { $0.id == "navigation-title" }
            XCTAssertEqual(titles.map(\.text), ["Items"], said)
            XCTAssertEqual(titles.map(\.heading), [true], said)
            XCTAssertFalse(capture.elements.contains { $0.id != "navigation-title" && $0.text == "Items" }, said)
        }
    }

    /// Folded, iPhone Duo's outer display stands the opened item's Back on
    /// a bar down its side, not in the navigation bar at its top: the
    /// starter's opened item there has one `back`, as on an iPhone, so no
    /// rule takes it for a form the user must confirm. Opt
    /// in as the tests above.
    func testTheStartersOpenedItemFoldedOnAnIPhoneDuoHasItsSideBarsBack() throws {
        try optIn()
        let starter = IOSHost.runtimePackage.deletingLastPathComponent().appendingPathComponent("templates/app")
        let copy = try IOSHostTests.copy(of: starter)
        defer { try? FileManager.default.removeItem(at: IOSHostTests.scratch) }
        let scratch = IOSHostTests.scratch.appendingPathComponent("sim")
        let hosts = try SimulatorHosts { device in
            try Simulator.leased(device) { simulator in
                try IOSHost(package: copy, product: "TideStarterScenes", scratch: scratch.appendingPathComponent(device), simulator: simulator)
            }
        }
        defer { hosts.close() }
        let outer = Variant("iphone-duo-outer-light", platform: "iPhone Duo", width: 466, height: 678)
        let iPhone = Variant("iphone-light", platform: "iPhone", width: 393, height: 852)
        for variant in [outer, iPhone] {
            let capture = try Captures.capture(hosts, "detail", store: variant, to: scratch.appendingPathComponent("\(variant.id).png").path)
            let said = "\(variant.id): \(capture.elements.map { "\($0.role) \($0.id) \($0.label ?? "") \($0.frame) \($0.hit ?? [])" })"
            let backs = capture.elements.filter { $0.role == "back" }
            XCTAssertEqual(backs.count, 1, said)
            // Touched in no less than the target, as `target_size` measures it.
            let touched = try XCTUnwrap(backs.first.map { $0.hit ?? $0.frame }, said)
            XCTAssertGreaterThanOrEqual(min(touched[2], touched[3]), 44, said)
            if variant == outer { XCTAssertGreaterThan(touched[0], 380, "on the side bar, not the top's leading edge: \(said)") }
        }
    }

    /// A `Toggle` in a `Form` is one labelled `toggle`: the `UISwitch` iOS
    /// draws in its row is read as its `part`, named as it is, never a
    /// second, unnamed toggle, on iPhone and iPad. Opt in
    /// as the test above.
    func testAFormTogglesSwitchIsAPartOfItsToggleNamedAsItIs() throws {
        try optIn()
        let copy = try IOSHostTests.copyOfTasks()
        defer { try? FileManager.default.removeItem(at: IOSHostTests.scratch) }
        let screens = copy.appendingPathComponent("Sources/TasksApp/Screens.swift")
        let text = try String(contentsOf: screens, encoding: .utf8)
        let title = "            Text(item.title).font(.title2).accessibilityAddTraits(.isHeader).semantic(TasksID.detailTitle)\n"
        XCTAssertTrue(text.contains(title))
        try text.replacingOccurrences(of: title, with: "            Toggle(\"Sara\", isOn: .constant(true)).accessibilityIdentifier(\"share-sara\")\n")
            .write(to: screens, atomically: true, encoding: .utf8)
        let scratch = IOSHostTests.scratch.appendingPathComponent("sim")
        let hosts = try leased(copy, scratch)
        defer { hosts.close() }
        for variant in ["iphone-light", "ipad-light"] {
            let path = scratch.appendingPathComponent("\(variant).png").path
            XCTAssertNil(hosts.handle(HostCommand(.open, session: "a", scenario: "detail", finished: true, variant: variant)).error)
            let elements = try XCTUnwrap(hosts.handle(HostCommand(.capture, session: "a", path: path)).capture).elements
            _ = hosts.handle(HostCommand(.close, session: "a"))
            let toggles = elements.filter { $0.role == "toggle" }
            XCTAssertEqual(toggles.filter { !$0.part }.map(\.label), ["Sara"], "\(variant): one toggle, labelled: \(toggles)")
            XCTAssertEqual(toggles.first { !$0.part }?.id, "share-sara", variant)
            XCTAssertTrue(toggles.allSatisfy { $0.label == "Sara" }, "\(variant): its switch named as it is: \(toggles)")
        }
    }

    /// A `.confirmationAction` Save, its label a `Text` as the starter's,
    /// in a navigation bar, a split view's detail column's on iPad, is the
    /// screen's prominent action, its `.cancellationAction` Cancel not:
    /// SwiftUI draws a bar item's text with no `UILabel`, and a 2026-12-15
    /// trial read the starter's Save plain. Opt in as the tests above.
    func testABarsConfirmationIsProminentInASplitViewOnIPad() throws {
        try optIn()
        let copy = try IOSHostTests.copyOfTasks()
        defer { try? FileManager.default.removeItem(at: IOSHostTests.scratch) }
        let screens = copy.appendingPathComponent("Sources/TasksApp/Screens.swift")
        let text = try String(contentsOf: screens, encoding: .utf8)
        let settings = "            Button(\"Settings\", systemImage: \"gearshape\") { send(.openSettings) }\n"
        XCTAssertTrue(text.contains(settings))
        try text.replacingOccurrences(of: settings, with: """
                    ToolbarItem(placement: .cancellationAction) {
                        Button { send(.openSettings) } label: { Text("Cancel") }.accessibilityIdentifier("cancel")
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        Button { send(.openSettings) } label: { Text("Save") }.keyboardShortcut(.defaultAction).accessibilityIdentifier("save")
                    }

            """).write(to: screens, atomically: true, encoding: .utf8)
        let scratch = IOSHostTests.scratch.appendingPathComponent("sim")
        let hosts = try leased(copy, scratch)
        defer { hosts.close() }
        for (scenario, variant) in [("list-loaded", "iphone-light"), ("list-sidebar", "ipad-light")] {
            let path = scratch.appendingPathComponent("\(variant).png").path
            XCTAssertNil(hosts.handle(HostCommand(.open, session: "a", scenario: scenario, finished: true, variant: variant)).error)
            let elements = try XCTUnwrap(hosts.handle(HostCommand(.capture, session: "a", path: path)).capture).elements
            _ = hosts.handle(HostCommand(.close, session: "a"))
            let prominent = ["save", "cancel"].map { id in elements.first { $0.id == id }?.prominent }
            XCTAssertEqual(prominent, [true, false], "\(variant): \(elements)")
        }
    }

    /// Stock iPad controls as the rules measure them: a sheet's section
    /// header is text though a field of the covered screen lies behind it,
    /// its `Stepper`'s halves are parts, nothing of the covered screen is
    /// read unless touches reach it; and a bar's stock `+`, drawn narrower than 44 pt, carries the
    /// area UIKit gives it, one the app frames smaller none that large. A
    /// 2026-12-15 trial had 18 warnings of these. Opt in as the tests above.
    func testAnIPadSheetAndABarsStockItemsAreReadAsUIKitHitsThem() throws {
        try optIn()
        let copy = try IOSHostTests.copyOfTasks()
        defer { try? FileManager.default.removeItem(at: IOSHostTests.scratch) }
        let screens = copy.appendingPathComponent("Sources/TasksApp/Screens.swift")
        var text = try String(contentsOf: screens, encoding: .utf8)
        for (old, new) in [
            ("            Button(\"Settings\", systemImage: \"gearshape\") { send(.openSettings) }\n", """
                        ToolbarItem(placement: .primaryAction) {
                            Button("Add", systemImage: "plus") { send(.openSettings) }.accessibilityIdentifier("stock")
                        }
                        ToolbarItem(placement: .cancellationAction) {
                            Button { send(.openSettings) } label: { Text("OK") }.accessibilityIdentifier("words")
                        }
                        ToolbarItem(placement: .cancellationAction) {
                            Button { send(.openSettings) } label: { Image(systemName: "minus").frame(width: 16, height: 16) }
                                .buttonStyle(.plain).accessibilityLabel("Less").accessibilityIdentifier("framed")
                        }

            """),
            // In the dark the sheet lets touches through to the screen behind.
            ("struct TasksRoot: View {\n", "struct TasksRoot: View {\n    @Environment(\\.colorScheme) private var scheme\n"),
            ("            #if os(macOS)\n            .frame(", """
                        .presentationDetents(scheme == .dark ? [.medium] : [.large])
                        .presentationBackgroundInteraction(scheme == .dark ? .enabled : .automatic)
                        #if os(macOS)
                        .frame(
            """),
            // Fields down the whole screen behind, so one lies under the header.
            ("        screens.sheet(", """
                    screens.overlay {
                        VStack(spacing: 0) { ForEach(0..<40) { TextField("Behind", text: .constant("Behind \\($0)")).accessibilityIdentifier("behind-\\($0)") } }
                            .opacity(state.sheet == .compose ? 1 : 0)
                    }
                    .sheet(
            """),
            ("                    LabeledContent {\n", """
                                Section {
                                    Stepper(value: .constant(3), in: 0...10) { Text("Days") }.accessibilityIdentifier("days")
                                    TextField("Name", text: .constant("Soup")).accessibilityIdentifier("sheet.name")
                                } header: {
                                    Text("Monstera by the window")
                                }
                                LabeledContent {

            """),
        ] {
            XCTAssertTrue(text.contains(old), old)
            text = text.replacingOccurrences(of: old, with: new)
        }
        try text.write(to: screens, atomically: true, encoding: .utf8)
        let scratch = IOSHostTests.scratch.appendingPathComponent("sim")
        let hosts = try leased(copy, scratch)
        defer { hosts.close() }
        func elements(_ scenario: String, _ variant: String = "ipad-light") throws -> [Element] {
            let path = scratch.appendingPathComponent("\(scenario).png").path
            XCTAssertNil(hosts.handle(HostCommand(.open, session: "a", scenario: scenario, finished: true, variant: variant)).error)
            defer { _ = hosts.handle(HostCommand(.close, session: "a")) }
            return try XCTUnwrap(hosts.handle(HostCommand(.capture, session: "a", path: path)).capture).elements
        }
        let sheet = try elements("compose")
        XCTAssertEqual(sheet.filter { $0.label?.lowercased() == "monstera by the window" }.map(\.role), ["text"], "\(sheet)")
        XCTAssertEqual(sheet.filter { $0.role == "text_field" }.map(\.id), ["sheet.name"], "only the sheet's field: \(sheet)")
        XCTAssertFalse(sheet.contains { $0.id == "stock" }, "nothing of the covered bar: \(sheet)")
        let halves = sheet.filter { $0.role == "button" && $0.id.hasPrefix("days") }
        XCTAssertEqual(halves.map(\.part), [true, true], "\(sheet)")
        let through = try elements("compose", "ipad-dark")
        XCTAssertTrue(through.contains { $0.id == "stock" }, "a screen touches reach is read: \(through)")
        XCTAssertEqual(through.filter { $0.label?.lowercased() == "monstera by the window" }.map(\.role), ["text"], "no field of the layer behind: \(through)")
        let list = try elements("list-sidebar")
        let stock = try XCTUnwrap(list.first { $0.id == "stock" }), framed = try XCTUnwrap(list.first { $0.id == "framed" })
        XCTAssertGreaterThanOrEqual((stock.hit ?? stock.frame)[2], 44, "\(stock)")
        XCTAssertLessThan((framed.hit ?? framed.frame)[2], 44, "\(framed)")
    }

    /// A bar's stock `+`, drawn narrower than 44 pt, carries the area UIKit
    /// gives it whether it is enabled or not, on iPhone and iPad; a small
    /// button the app draws itself carries none that large. Opt in as the
    /// tests above.
    func testABarsStockButtonHasItsHitAreaWhileDisabled() throws {
        try optIn()
        let copy = try IOSHostTests.copyOfTasks()
        defer { try? FileManager.default.removeItem(at: IOSHostTests.scratch) }
        let screens = copy.appendingPathComponent("Sources/TasksApp/Screens.swift")
        var text = try String(contentsOf: screens, encoding: .utf8)
        for (old, new) in [
            ("            Button(\"Settings\", systemImage: \"gearshape\") { send(.openSettings) }\n", """
                        ToolbarItem(placement: .primaryAction) {
                            Button("Add", systemImage: "plus") { send(.openSettings) }.disabled(scheme == .dark).accessibilityIdentifier("stock")
                        }
                        ToolbarItem(placement: .cancellationAction) {
                            Button { send(.openSettings) } label: { Image(systemName: "minus").frame(width: 16, height: 16) }
                                .buttonStyle(.plain).accessibilityLabel("Less").accessibilityIdentifier("framed")
                        }

            """),
            // Disabled in the dark.
            ("public struct TaskListScreen: View {\n", "public struct TaskListScreen: View {\n    @Environment(\\.colorScheme) private var scheme\n"),
        ] {
            XCTAssertTrue(text.contains(old), old)
            text = text.replacingOccurrences(of: old, with: new)
        }
        try text.write(to: screens, atomically: true, encoding: .utf8)
        let scratch = IOSHostTests.scratch.appendingPathComponent("sim")
        let hosts = try leased(copy, scratch)
        defer { hosts.close() }
        for (platform, width, height) in [("iPhone", 393, 852), ("iPad", 1032, 1376)] as [(String, Double, Double)] {
            let areas = try [false, true].map { dark in
                let variant = Variant("\(platform)-\(dark ? "dark" : "light")", platform: platform, width: width, height: height, dark: dark)
                let elements = try Captures.capture(hosts, "list-loaded", store: variant, to: scratch.appendingPathComponent("\(variant.id).png").path).elements
                let stock = try XCTUnwrap(elements.first { $0.id == "stock" }), framed = try XCTUnwrap(elements.first { $0.id == "framed" })
                XCTAssertEqual(stock.enabled, !dark, "\(platform): \(stock)")
                XCTAssertLessThan((framed.hit ?? framed.frame)[2], 44, "\(variant.id): \(framed)")
                return stock.hit ?? stock.frame
            }
            XCTAssertGreaterThanOrEqual(min(areas[0][2], areas[0][3]), 44, "\(platform), enabled: \(areas)")
            XCTAssertEqual(areas[1], areas[0], "\(platform): disabled as enabled")
        }
    }

    /// A Form row's menu `Picker` and `DatePicker`, compact or a calendar,
    /// are each one `picker` with the ID given them, and a button the app
    /// frames in a row stays a `button`. Opt in as the tests above.
    func testAnIPadFormsPickerAndDatePickerAreEachOnePickerWithItsID() throws {
        try optIn()
        let copy = try IOSHostTests.copyOfTasks()
        defer { try? FileManager.default.removeItem(at: IOSHostTests.scratch) }
        let screens = copy.appendingPathComponent("Sources/TasksApp/Screens.swift")
        let text = try String(contentsOf: screens, encoding: .utf8)
        let title = "            Text(item.title).font(.title2).accessibilityAddTraits(.isHeader).semantic(TasksID.detailTitle)\n"
        XCTAssertTrue(text.contains(title))
        let date = "selection: .constant(Date(timeIntervalSince1970: 1_700_000_000)), displayedComponents: .date"
        try text.replacingOccurrences(of: title, with: """
                    Picker(selection: .constant("a")) { Text("Light").tag("a") } label: { Text("Roast") }.accessibilityIdentifier("roast")
                    DatePicker(\(date)) { Text("Roasted On") }.accessibilityIdentifier("roasted")
                    DatePicker(\(date)) { Text("Opened") }.datePickerStyle(.graphical).disabled(true).accessibilityIdentifier("opened")
                    HStack {
                        Text("Act")
                        Button {} label: { Text("Go").frame(width: 60, height: 30) }.buttonStyle(.borderless).accessibilityIdentifier("go")
                    }

        """).write(to: screens, atomically: true, encoding: .utf8)
        let scratch = IOSHostTests.scratch.appendingPathComponent("sim")
        let hosts = try leased(copy, scratch)
        defer { hosts.close() }
        XCTAssertNil(hosts.handle(HostCommand(.open, session: "a", scenario: "detail", finished: true, variant: "ipad-light")).error)
        let path = scratch.appendingPathComponent("detail.png").path
        let elements = try XCTUnwrap(hosts.handle(HostCommand(.capture, session: "a", path: path)).capture).elements
        let pickers = elements.filter { $0.role == "picker" }
        XCTAssertEqual(pickers.map(\.id), ["roast", "roasted", "opened"], "\(elements)")
        XCTAssertEqual(pickers.map(\.label), ["Roast, Light", "Date Picker", "Opened"])
        XCTAssertEqual(pickers[1].value?.hasSuffix("2023"), true, "\(pickers[1])")
        XCTAssertEqual(pickers.map(\.enabled), [true, true, false])
        let buttons = elements.filter { $0.role == "button" && !$0.id.hasPrefix("detail.") }
        XCTAssertEqual(buttons.map(\.id), ["go"], "no day or month of the calendar's")
        XCTAssertEqual(buttons.first?.frame[3], 30)
    }

    /// Words an app's animation still moves as the screen is captured are
    /// drawn where they are read, on iPhone and iPad: at its end, whole. On
    /// their way, a frame 40 pt tall was read as 226. Opt in as the tests
    /// above.
    func testWordsOnTheirWayAreDrawnWhereTheyAreRead() throws {
        try capture("Sliding()", declared: """

            struct Sliding: View {
                @State private var down = false
                var body: some View {
                    VStack(spacing: 0) {
                        Color.clear.frame(height: down ? 200 : 0)
                        Text("Words").foregroundStyle(.black).frame(width: 100, height: 40)
                            .background(.black, ignoresSafeAreaEdges: []).accessibilityIdentifier("words")
                        Spacer(minLength: 0)
                    }
                    .frame(maxWidth: .infinity).background(.white)
                    .onAppear { withAnimation(.easeInOut(duration: 0.8)) { down = true } }
                }
            }

            """, whole: true) { elements, variant, file, line in
            let frame = try XCTUnwrap(elements.first { $0.id == "words" }, "\(variant): \(elements)", file: file, line: line).frame
            let picture = try Pixels(IOSHostTests.scratch.appendingPathComponent("sim/\(variant).png").path)
            XCTAssertEqual(frame[3], 40, accuracy: 0.5, variant, file: file, line: line)
            let own = picture.within(x: frame[0] + 1, y: frame[1] + 1, width: frame[2] - 2, height: frame[3] - 2)
            XCTAssertTrue(!own.isEmpty && own.allSatisfy { $0.red + $0.green + $0.blue < 0.3 }, "\(variant): drawn elsewhere than \(frame)", file: file, line: line)
        }
    }

    /// A `ProgressView` and a `Gauge` are each one `progress`, on iPhone and
    /// iPad: the app's message its text, without the words UIKit gives the
    /// indicator, in the font and the color it is drawn in, never the
    /// indicator's; how far it is its value, none for a spinner's. Opt in as
    /// the tests above.
    func testAProgressViewAndAGaugeAreReadWithTheirMessageAndHowFarTheyAre() throws {
        try optIn()
        let copy = try IOSHostTests.copyOfTasks()
        defer { try? FileManager.default.removeItem(at: IOSHostTests.scratch) }
        let screens = copy.appendingPathComponent("Sources/TasksApp/Screens.swift")
        let text = try String(contentsOf: screens, encoding: .utf8)
        let title = "            Text(item.title).font(.title2).accessibilityAddTraits(.isHeader).semantic(TasksID.detailTitle)\n"
        XCTAssertTrue(text.contains(title))
        try text.replacingOccurrences(of: title, with: """
                    ProgressView { Text("Loading your items…").font(.caption).foregroundStyle(Color(.sRGB, red: 0.1, green: 0.1, blue: 0.9)) }
                        .accessibilityIdentifier("spinner")
                    ProgressView(value: 1, total: 4) { Text("Copying") }.tint(.red).accessibilityIdentifier("bar")
                    ProgressView().accessibilityIdentifier("bare")
                    Gauge(value: 15, in: 10...20) { Text("Water") }.accessibilityIdentifier("gauge")

        """).write(to: screens, atomically: true, encoding: .utf8)
        let scratch = IOSHostTests.scratch.appendingPathComponent("sim")
        let hosts = try leased(copy, scratch)
        defer { hosts.close() }
        for variant in ["iphone-light", "ipad-light"] {
            let path = scratch.appendingPathComponent("\(variant).png").path
            XCTAssertNil(hosts.handle(HostCommand(.open, session: "a", scenario: "detail", finished: true, variant: variant)).error)
            let all = try XCTUnwrap(hosts.handle(HostCommand(.capture, session: "a", path: path)).capture).elements
            _ = hosts.handle(HostCommand(.close, session: "a"))
            let elements = all.filter { $0.role == "progress" }
            XCTAssertEqual(elements.map(\.id), ["spinner", "bar", "bare", "gauge"], "\(variant): \(all)")
            XCTAssertEqual(elements.map(\.text), ["Loading your items…", "Copying", nil, "Water"], variant)
            XCTAssertEqual(elements.map(\.value), [nil, "25%", nil, "50%"], variant)
            let spinner = try XCTUnwrap(elements.first), bar = try XCTUnwrap(elements.dropFirst().first)
            XCTAssertEqual(spinner.points, 12, "\(variant): the caption's")
            let drawn = try XCTUnwrap(spinner.foreground.flatMap { UInt32($0.dropFirst(), radix: 16) }, variant)
            XCTAssertGreaterThan(Double(drawn & 0xFF), Double(drawn >> 16 & 0xFF) + 100, "\(variant): the text's blue, not the spinner's grey: \(spinner)")
            let label = try XCTUnwrap(bar.foreground.flatMap { UInt32($0.dropFirst(), radix: 16) }, variant)
            XCTAssertEqual(Double(label >> 16 & 0xFF), Double(label & 0xFF), accuracy: 12, "\(variant): the label's grey, not the bar's red: \(bar)")
            XCTAssertNil(elements.last?.foreground, variant)
        }
    }

    /// A Swift Charts `Chart` is a `chart` on iPhone and iPad, never a
    /// `progress`: one element with the label and the value the app gives
    /// it, its marks none of their own, one the app makes one element of
    /// as one it leaves as Swift Charts makes it. Opt in as the tests above.
    func testAChartIsAChartWithItsLabelAndValueAndItsMarksAreNoneOfTheirOwn() throws {
        try capture("Laps()", declared: """

            import Charts

            struct Laps: View {
                let laps: [(lap: Int, time: Double)] = [(1, 36.8), (2, 37.2), (3, 38.4)]
                var body: some View {
                    Chart {
                        ForEach(laps, id: \\.lap) { BarMark(x: .value("Lap", "\\($0.lap)"), y: .value("Time", $0.time)) }
                        RuleMark(y: .value("Target", 38.0)).annotation(position: .top) { Text("Target 38.0") }
                    }
                    .frame(height: 200)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("Laps")
                    .accessibilityValue("3 laps, best 36.8")
                    .accessibilityIdentifier("laps")
                    Chart(laps, id: \\.lap) { BarMark(x: .value("Lap", "\\($0.lap)"), y: .value("Time", $0.time)) }
                        .frame(height: 100)
                        .accessibilityLabel("Times")
                }
            }

            """) { elements, variant, file, line in
            let charts = elements.filter { $0.role == "chart" }
            XCTAssertEqual(charts.map(\.id), ["laps", "chart"], "\(variant): \(elements)", file: file, line: line)
            XCTAssertEqual(charts.map(\.label), ["Laps", "Times"], variant, file: file, line: line)
            XCTAssertEqual(charts.first?.value, "3 laps, best 36.8", variant, file: file, line: line)
            XCTAssertGreaterThanOrEqual(charts.first?.frame[3] ?? 0, 200, "\(variant): its frame, at least the chart's", file: file, line: line)
            XCTAssertEqual(elements.filter { $0.role == "progress" }.map(\.id), [], "\(variant): a chart is no progress", file: file, line: line)
            XCTAssertEqual(elements.filter { ["1", "2", "3", "Target 38.0"].contains($0.label ?? $0.text ?? "") }.map(\.id), [],
                           "\(variant): a chart's marks are its own", file: file, line: line)
        }
    }

    /// A chart the app makes one element of in a section, as the starter's
    /// screens hold one, named by its semantic ID, is a `chart` with its
    /// label and its value on iPhone and iPad, its marks intervals, of
    /// which Swift Charts makes no chart descriptor, never a `progress`
    /// (a QA trial of 0.1.86 read one as a `progress`). Opt in as the
    /// tests above.
    func testAChartInASectionIsAChart() throws {
        try capture("FeedsChart()", declared: """

            import Charts

            struct FeedsChart: View {
                var body: some View {
                    Section {
                        VStack {
                            Chart {
                                ForEach(0..<3, id: \\.self) {
                                    RectangleMark(
                                        xStart: .value("Feed", Double($0) + 0.7), xEnd: .value("Feed", Double($0) + 1.3),
                                        yStart: .value("Rise", 0), yEnd: .value("Rise", Double($0) * 60)
                                    )
                                }
                                RuleMark(y: .value("Doubled", 100))
                            }
                            .chartXAxis(.hidden)
                            .frame(height: 200)
                            Text("Oldest feed on the left.").font(.caption)
                        }
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel("Rise of each feed")
                        .accessibilityValue("3 feeds, 1 doubled")
                        .semantic("feeds.chart")
                    } header: { Text("Rise") }
                }
            }

            """) { elements, variant, file, line in
            let charts = elements.filter { $0.role == "chart" }
            XCTAssertEqual(charts.map(\.id), ["feeds.chart"], "\(variant): \(elements)", file: file, line: line)
            XCTAssertEqual(charts.map(\.label), ["Rise of each feed"], variant, file: file, line: line)
            XCTAssertEqual(charts.map(\.value), ["3 feeds, 1 doubled"], variant, file: file, line: line)
            XCTAssertGreaterThanOrEqual(charts.first?.frame[3] ?? 0, 200, "\(variant): its frame, at least the chart's", file: file, line: line)
            XCTAssertEqual(elements.filter { $0.role == "progress" }.map(\.id), [], "\(variant): a chart is no progress", file: file, line: line)
        }
    }

    /// A button that is a picture, a two-color `Canvas` or an image under a
    /// label, has no text color and is not prominent, on iPhone and iPad; a
    /// caption under one is read as faint as it is, and a
    /// `.borderedProminent` button, a large one and one with a symbol alone
    /// among them, is prominent. Opt in as the tests above.
    func testAPictureButtonHasNoTextColorAndIsNotProminent() throws {
        try capture("PictureButtons()", declared: PictureButtons.source, PictureButtons.check)
    }

    /// A tray's cells, plain buttons each labelled by a filled drawing, are
    /// no prominent action on iPhone and iPad; the `.borderedProminent` ones
    /// beside them, one tinted, are. Opt in as the tests above.
    func testAPlainButtonLabelledByAFilledDrawingIsNotProminent() throws {
        try capture("TrayButtons()", declared: TrayButtons.source, TrayButtons.check)
    }

    /// A button on a saturated color of the app's own, in a clear bar over it
    /// or in the screen, is not prominent on iPhone and iPad; a
    /// `.borderedProminent` one there is. Opt in as the tests above.
    func testAButtonOnAColoredGroundIsNotProminentByIt() throws {
        try capture("GroundButtons()", declared: GroundButtons.source, whole: true) { elements, variant, file, line in
            GroundButtons.check(elements, GroundButtons.content + GroundButtons.bar, variant, file: file, line: line)
        }
    }

    /// A segmented `Picker`'s segments over a gradient are tabs, none
    /// prominent, whichever is chosen, on iPhone and iPad, light and dark; a
    /// `.borderedProminent` button beside them is. Opt in as the tests above.
    func testASegmentOverAGradientIsATabAndNotProminent() throws {
        let dark = Variant("ipad-dark", platform: "iPad", width: 820, height: 1180, dark: true)
        try capture("SegmentButtons()", declared: SegmentButtons.source, whole: true, besides: [dark], SegmentButtons.check)
    }

    /// A `.borderedProminent` button over most of a `Canvas`, near the foot
    /// of a scrolled column, is prominent, its background its tint, on
    /// iPhone and iPad, and on an iPhone at accessibility3. Opt in as the
    /// tests above.
    func testAFilledButtonOverMostOfADrawingIsReadByItsFill() throws {
        let large = Variant("iphone-accessibility3", platform: "iPhone", width: 393, height: 852, textSize: "accessibility3")
        try capture("BasketButtons()", declared: BasketButtons.source, whole: true, besides: [large], BasketButtons.check)
    }

    /// A scroll view the app fills with nothing over a hidden `Canvas` of
    /// tiles larger than it has no background, and one it fills has its
    /// fill, on iPhone, iPad and iPhone Duo unfolded at accessibility3. Opt
    /// in as the tests above.
    func testAScrollViewOverADrawingHasABackgroundOnlyWhereTheAppFillsIt() throws {
        let inner = Variant("iphone-duo-inner-accessibility3", platform: "iPhone Duo", width: 951, height: 669, textSize: "accessibility3")
        try capture("TiledScrolls()", declared: TiledScrolls.source, whole: true, besides: [inner], TiledScrolls.check)
    }

    /// Nor has one whose drawing ends short of its foot, under its cards'
    /// shadows, and one the app fills over a drawing of its size has its
    /// fill, on iPhone and iPad. Opt in as the tests above.
    func testAScrollViewOnADrawingShortOfItsFootHasNoBackground() throws {
        for filled in [false, true] {
            try capture("TableSlips(filled: \(filled))", declared: TableSlips.source, whole: true) {
                try TableSlips.check($0, filled: filled, "\($1), filled \(filled)", file: $2, line: $3)
            }
        }
    }

    /// A button's words over a bar of shapes are as faint as they are drawn,
    /// whichever covers more, on iPhone and iPad, as words alone and words in
    /// a fill are. Opt in as the tests above.
    func testWordsOverABarOfShapesAreReadAsTheyAreDrawn() throws {
        try capture("ShapeButtons()", declared: ShapeButtons.source, ShapeButtons.check)
    }

    /// A row's button holding an answer in a bubble, a fill or a `Canvas`,
    /// is read by its words on iPhone and iPad, never by the bubble's edge:
    /// a 2026-12-18 QA trial read a `Canvas` bubble's at 1.05:1. Opt in as
    /// the tests above.
    func testABubbleInARowsButtonIsNoneOfItsWords() throws {
        try capture("BubbleButtons()", declared: BubbleButtons.source, BubbleButtons.check)
    }

    /// A `.bordered` button's words at accessibility3 are read in their own
    /// color on iPhone and iPad, never in the ground's its pill's round
    /// corners show. Opt in as the tests above.
    func testTheGroundOutsideAPillsCornersIsNoneOfItsWords() throws {
        try capture("PillButtons()", declared: PillButtons.source, PillButtons.check)
    }

    /// A button of words in several colors over an outlined, shadowed shape
    /// is read by its words on iPhone and iPad, dark and right to left, never
    /// by the outline or a picture hung over its top. Opt in as the tests
    /// above.
    func testAPegOverANotesTopIsNoneOfItsWords() throws {
        try capture("NoteButtons()", declared: NoteButtons.source, NoteButtons.check)
    }

    /// A button is read by the words its own label draws on iPhone and iPad,
    /// never by another element's struck over its drawing. Opt in as the
    /// tests above.
    func testASumStruckOverAButtonsDrawingIsNoneOfItsWords() throws {
        try capture("StruckButtons()", declared: StruckButtons.source, whole: true, StruckButtons.check)
    }

    /// A button's words of several lines over a gradient are read each line
    /// on the ground beside it on iPhone and iPad, never as a band of the
    /// ground. Opt in as the tests above.
    func testWordsOverAGradientAreReadOnTheGroundBesideEachLine() throws {
        try capture("GradientButtons()", declared: GradientButtons.source, whole: true, GradientButtons.check)
    }

    /// A button's words are read as they are drawn wherever a light behind
    /// them falls on iPhone and iPad, never as the light. Opt in as the tests
    /// above.
    func testWordsOverALightAreNeverReadAsTheLight() throws {
        try capture("LitButtons()", declared: LitButtons.source, whole: true, LitButtons.check)
    }

    /// A button's words over a blurred patch are read as they are drawn on
    /// iPhone and iPad, never as the patch. Opt in as the tests above.
    func testWordsOverABlurredPatchAreNeverReadAsThePatch() throws {
        try capture("HaloButtons()", declared: HaloButtons.source, whole: true, HaloButtons.check)
    }

    /// A text that runs onto another ground is read on the one it shows
    /// least on, on iOS too.
    func testWordsThatRunOntoADrawingAreReadOnIt() throws {
        try capture("KiteNotes()", declared: KiteNotes.source, whole: true, KiteNotes.check)
    }

    /// A step's sentence joined with its number is never read on the
    /// number's disc on iPhone and iPad. Opt in as the tests above.
    func testAJoinedSentenceIsNeverReadOnItsNumbersDisc() throws {
        let dark = Variant("iphone-dark", platform: "iPhone", width: 393, height: 852, dark: true)
        try capture("NumberedSteps()", declared: NumberedSteps.source, whole: true, besides: [dark], NumberedSteps.check)
    }

    /// A button's words are read for an ellipsis where their letters are
    /// drawn on iPhone and iPad, never in the paper under them, whole or
    /// scrolled under the head of their list. Opt in as the tests above.
    func testANotesPaperUnderItsWordsIsNoEllipsisOfTheirs() throws {
        try capture("TornNotes()", declared: TornNotes.source, whole: true, TornNotes.check)
    }

    /// A row a step turned from the newest turn, whole in two lines on a
    /// ground that runs from color to color, is not `truncated` on iPhone
    /// and iPad; one a line limit cuts is. Opt in as the tests above.
    func testARowOfTwoLinesOnARunningGroundIsNoCutLine() throws {
        try capture("TurnedRows(turned: item.done)", declared: TurnedRows.source, whole: true, toggled: true, TurnedRows.check)
    }

    /// A line in the column a button's label is, drawn cut with an ellipsis
    /// under its name, makes the button `truncated` on iPhone and iPad; the
    /// same line wrapped whole does not. Opt in as the tests above.
    func testALineCutUnderAButtonsNameSaysSoAndOneWrappedWholeDoesNot() throws {
        try capture("KeyColumns()", declared: KeyColumns.source, whole: true, KeyColumns.check)
    }

    /// Words an opaque drawing hides more than half of are `covered` on
    /// iPhone and iPad, as on the Mac. Opt in as the tests above.
    func testWordsAnOpaqueDrawingHidesAreCovered() throws {
        try capture("CoveredWords()", declared: CoveredWords.source, CoveredWords.check)
    }

    /// A line whose foot a button's own fill hides is `under` that button
    /// on iPhone and iPad, as on the Mac. Opt in as the tests above.
    func testALineAButtonHidesPartOfIsUnderIt() throws {
        try capture("HiddenLines()", declared: HiddenLines.source, HiddenLines.check)
    }

    /// A selectable text, as the starter's note, is one `text` on iPhone
    /// and iPad, never a `text` and a `progress` (a 2026-12-21 QA trial read
    /// the note as both). Opt in as the tests above.
    func testASelectableTextIsOneTextAndNoProgress() throws {
        try capture("SelectableNote()", declared: SelectableNote.source, SelectableNote.check)
    }

    /// A figure the app makes one element of, a text by its trait, keeps the
    /// value the app gives it on iPhone and iPad, as on the Mac. Opt in as
    /// the tests above.
    func testATextTheAppGivesAValueHasIt() throws {
        try capture("ValuedTexts()", declared: ValuedTexts.source, ValuedTexts.check)
    }

    /// A value the app draws, a drawing one adjusts and a slider are read
    /// with the values the app gives them on iPhone and iPad, as on the Mac.
    /// Opt in as the tests above.
    func testASliderAndADrawnControlHaveTheValuesTheAppGivesThem() throws {
        try capture("DrawnDials()", declared: DrawnDials.source, whole: true, DrawnDials.check)
    }

    /// Words a `.clipped()` room cuts are `truncated` on iPhone and iPad, as
    /// on the Mac. Opt in as the tests above.
    func testWordsAClippedRoomCutsAreTruncated() throws {
        try capture("ClippedWords()", declared: ClippedWords.source, ClippedWords.check)
    }

    /// A line in Nastaliq is `truncated` on iPhone and iPad only where it is
    /// cut, and `overlaps` quote such texts as the app wrote them, as on the
    /// Mac. Opt in as the tests above.
    func testWordsInNastaliqAreMeasuredAndQuotedAsTheAppWroteThem() throws {
        let nastaliq = [("iPhone", 393.0, 852.0), ("iPad", 1032, 1376)].flatMap { platform, width, height in
            ["ur", "pa-Aran"].map { Variant("\(platform)-\($0)", platform: platform, width: width, height: height, locale: $0) }
        }
        try capture("NastaliqWords()", declared: NastaliqWords.source, besides: nastaliq, NastaliqWords.check)
    }

    /// A text a `TextRenderer` draws is a `text`, judged, on iPhone and iPad,
    /// as on the Mac. Opt in as the tests above.
    func testATextARendererDrawsIsATextAndAPictureWithANameIsNone() throws {
        try capture("RenderedTexts()", declared: RenderedTexts.source, whole: true, RenderedTexts.check)
    }

    /// Beside an open inspector on iPhone Duo's inner display, a sideways
    /// row's words its `.clipped()` room cuts, or that lie under the
    /// inspector's glass, have no color to judge; those in the room, and the
    /// inspector's own that scroll in it, have. Opt in as the tests above.
    func testWordsCutBesideOrUnderAnInspectorHaveNoColor() throws {
        try optIn()
        let copy = try IOSHostTests.copyOfTasks()
        defer { try? FileManager.default.removeItem(at: IOSHostTests.scratch) }
        let screens = copy.appendingPathComponent("Sources/TasksApp/Screens.swift")
        let text = try String(contentsOf: screens, encoding: .utf8)
        let form = "        Form {\n            Text(item.title).font(.title2)"
        XCTAssertTrue(text.contains(form))
        let scratch = IOSHostTests.scratch.appendingPathComponent("sim")
        let inner = Variant("iphone-duo-inner-light", platform: "iPhone Duo", width: 951, height: 669)
        for clipped in [true, false] {
            // Below the inspector's rows: a text drawn level with the cut
            // one, over its frame, leaves it unread whatever cuts it.
            try (text.replacingOccurrences(of: form, with: """
                    CutCords(clipped: \(clipped)).padding(.top, 320).inspector(isPresented: .constant(true)) { form }
                }

                private var form: some View {
            \(form)
            """) + CutCords.source).write(to: screens, atomically: true, encoding: .utf8)
            let hosts = try leased(copy, scratch.appendingPathComponent("\(clipped)"))
            defer { hosts.close() }
            let elements = try Captures.capture(hosts, "detail", store: inner, to: scratch.appendingPathComponent("\(clipped).png").path).elements
            try CutCords.check(elements, "clipped: \(clipped)")
            XCTAssertNotNil(elements.first { $0.id == "detail.toggle" }?.foreground, "the inspector's own: \(elements)")
        }
    }

    /// Has `check` judge a light iPhone's and iPad's capture of `view`,
    /// which the source `declared` declares, in an item's detail, or as the
    /// `whole` of it, in place of its form; and those in the variants
    /// `besides`. With `toggled`, a step marks the item done, or not, before
    /// each of the first two.
    private func capture(_ view: String, declared: String, whole: Bool = false, toggled: Bool = false, besides: [Variant] = [], _ check: ([Element], String, StaticString, UInt) throws -> Void) throws {
        try optIn()
        let copy = try IOSHostTests.copyOfTasks()
        defer { try? FileManager.default.removeItem(at: IOSHostTests.scratch) }
        let screens = copy.appendingPathComponent("Sources/TasksApp/Screens.swift")
        let text = try String(contentsOf: screens, encoding: .utf8)
        let title = "            Text(item.title).font(.title2).accessibilityAddTraits(.isHeader).semantic(TasksID.detailTitle)\n"
        var replaced = try XCTUnwrap(text.range(of: title))
        if whole {
            let form = try XCTUnwrap(text.range(of: "        Form {\n", options: .backwards, range: text.startIndex..<replaced.lowerBound))
            let end = try XCTUnwrap(text.range(of: "        .formStyle(.grouped)\n", range: replaced.upperBound..<text.endIndex))
            replaced = form.lowerBound..<end.upperBound
        }
        try (text.replacingCharacters(in: replaced, with: "            \(view)\n") + declared)
            .write(to: screens, atomically: true, encoding: .utf8)
        let scratch = IOSHostTests.scratch.appendingPathComponent("sim")
        let hosts = try leased(copy, scratch)
        defer { hosts.close() }
        for variant in ["iphone-light", "ipad-light"] {
            let path = scratch.appendingPathComponent("\(variant).png").path
            XCTAssertNil(hosts.handle(HostCommand(.open, session: "a", scenario: "detail", finished: true, variant: variant)).error)
            if toggled {
                XCTAssertNil(hosts.handle(HostCommand(.send, session: "a", action: .object(["toggle": .object(["id": .string("task-groceries")])]))).error)
            }
            let elements = try XCTUnwrap(hosts.handle(HostCommand(.capture, session: "a", path: path)).capture).elements
            _ = hosts.handle(HostCommand(.close, session: "a"))
            try check(elements, variant, #filePath, #line)
        }
        for variant in besides {
            let path = scratch.appendingPathComponent("\(variant.id).png").path
            try check(Captures.capture(hosts, "detail", store: variant, to: path).elements, variant.id, #filePath, #line)
        }
    }

    /// A Form section's header is a `container` read as a heading, whatever
    /// it holds, a `Label` or a text, on iPhone and iPad; its footer and its
    /// rows are none. Opt in as the tests above.
    func testAFormSectionsHeaderIsAHeadingWhateverItHolds() throws {
        try optIn()
        let copy = try IOSHostTests.copyOfTasks()
        defer { try? FileManager.default.removeItem(at: IOSHostTests.scratch) }
        let screens = copy.appendingPathComponent("Sources/TasksApp/Screens.swift")
        let text = try String(contentsOf: screens, encoding: .utf8)
        let title = "            Text(item.title).font(.title2).accessibilityAddTraits(.isHeader).semantic(TasksID.detailTitle)\n"
        XCTAssertTrue(text.contains(title))
        try text.replacingOccurrences(of: title, with: """
                    Section { Text("Row") } header: { Text("Plan") } footer: { Label("Foot", systemImage: "gift") }
                    Section { Text("Row") } header: { Label("Gift", systemImage: "gift") }

        """).write(to: screens, atomically: true, encoding: .utf8)
        let scratch = IOSHostTests.scratch.appendingPathComponent("sim")
        let hosts = try leased(copy, scratch)
        defer { hosts.close() }
        for variant in ["iphone-light", "ipad-light"] {
            let path = scratch.appendingPathComponent("\(variant).png").path
            XCTAssertNil(hosts.handle(HostCommand(.open, session: "a", scenario: "detail", finished: true, variant: variant)).error)
            let elements = try XCTUnwrap(hosts.handle(HostCommand(.capture, session: "a", path: path)).capture).elements
            _ = hosts.handle(HostCommand(.close, session: "a"))
            let headers = elements.filter { $0.role == "container" && $0.heading }.map(\.frame)
            let held = ["Plan", "Gift"].map { said in elements.first { $0.text == said }?.frame }
            XCTAssertEqual(headers, held, "\(variant): \(elements)")
        }
    }

    /// iOS draws a Form section's header and footer in a grey under 4.5:1
    /// in light, on iPhone and iPad, and the app's own color corrects each,
    /// as `contrast` (review/rules.mbt) tells it to: the starter's
    /// `text.secondary`, drawn here. Opt in as the tests above.
    func testAFormSectionsHeaderIsFaintUntilTheAppColorsIt() throws {
        try optIn()
        let copy = try IOSHostTests.copyOfTasks()
        defer { try? FileManager.default.removeItem(at: IOSHostTests.scratch) }
        let screens = copy.appendingPathComponent("Sources/TasksApp/Screens.swift")
        let text = try String(contentsOf: screens, encoding: .utf8)
        let title = "            Text(item.title).font(.title2).accessibilityAddTraits(.isHeader).semantic(TasksID.detailTitle)\n"
        XCTAssertTrue(text.contains(title))
        let quiet = "foregroundStyle(Color(.sRGB, red: 92 / 255, green: 92 / 255, blue: 97 / 255))"
        try text.replacingOccurrences(of: title, with: """
                    Section { Text("Row") } header: { Text("Stock header") } footer: { Text("Stock footer") }
                    Section { Text("Row") } header: { Text("Quiet header").\(quiet) } footer: { Text("Quiet footer").\(quiet) }

        """).write(to: screens, atomically: true, encoding: .utf8)
        let scratch = IOSHostTests.scratch.appendingPathComponent("sim")
        let hosts = try leased(copy, scratch)
        defer { hosts.close() }
        for variant in ["iphone-light", "ipad-light"] {
            let path = scratch.appendingPathComponent("\(variant).png").path
            XCTAssertNil(hosts.handle(HostCommand(.open, session: "a", scenario: "detail", finished: true, variant: variant)).error)
            let elements = try XCTUnwrap(hosts.handle(HostCommand(.capture, session: "a", path: path)).capture).elements
            _ = hosts.handle(HostCommand(.close, session: "a"))
            func contrast(_ said: String) throws -> Double {
                let element = try XCTUnwrap(elements.first { $0.text == said }, "\(variant): \(elements)")
                func rgb(_ hex: String?) throws -> UInt32 { try XCTUnwrap(hex.flatMap { UInt32($0.dropFirst(), radix: 16) }, "\(element)") }
                return try TideHost.Pixels.contrast(rgb(element.foreground), rgb(element.background))
            }
            for part in ["header", "footer"] {
                let stock = try contrast("Stock \(part)")
                XCTAssertTrue((3.0..<4.5).contains(stock), "\(variant), \(part): \(stock)")
                XCTAssertGreaterThan(try contrast("Quiet \(part)"), 4.5, "\(variant), \(part)")
            }
        }
    }

    /// An empty field's prompt is read with its color on iPhone and iPad,
    /// light and dark, whether its field is of one line or grows: iOS's own
    /// is under 3:1, the starter's editor's title's 4.5:1 and more. A field
    /// holding text has none; the starter's fields have their names, a
    /// capability screen's too, as has a field whose name is hidden, by the
    /// form `help screens` gives. Opt in as the tests above.
    func testAnEmptyFieldsPromptIsReadWithItsColorAndTheStartersReads() throws {
        try optIn()
        let starter = IOSHost.runtimePackage.deletingLastPathComponent().appendingPathComponent("templates/app")
        let copy = try IOSHostTests.copy(of: starter)
        defer { try? FileManager.default.removeItem(at: IOSHostTests.scratch) }
        let screens = copy.appendingPathComponent("Sources/TideStarterApp/Screens.swift")
        let text = try String(contentsOf: screens, encoding: .utf8)
        let note = "                Section {\n                    note\n                }\n"
        XCTAssertTrue(text.contains(note))
        try text.replacingOccurrences(of: note, with: note + """
                        Section {
                            TextField("Line", text: .constant(""), prompt: Text("Stock line")).accessibilityIdentifier("line")
                            TextField("Tall", text: .constant(""), prompt: Text("Stock tall"), axis: .vertical).accessibilityIdentifier("tall")
                            TextField("Full", text: .constant("Typed"), prompt: Text("Stock full")).accessibilityIdentifier("full")
                            TextField(text: .constant(""), prompt: Text("Stock untitled"), axis: .vertical) { EmptyView() }
                                .labelsHidden().accessibilityLabel(Text("Line")).accessibilityIdentifier("untitled")
                        }

        """).write(to: screens, atomically: true, encoding: .utf8)
        let scratch = IOSHostTests.scratch.appendingPathComponent("sim")
        func hosts(_ product: String) throws -> SimulatorHosts {
            try SimulatorHosts { device in
                try Simulator.leased(device) { simulator in
                    try IOSHost(package: copy, product: product, scratch: scratch.appendingPathComponent("\(product)-\(device)"), simulator: simulator)
                }
            }
        }
        let support = try hosts("TideStarterSupportScenes")
        let iphone = Variant("support", platform: "iPhone", width: 402, height: 874)
        let writing = try MacHostTests.start(support, "support-success", iphone, to: scratch.appendingPathComponent("support.png"))
        support.close()
        let message = writing.elements.filter { $0.role == "text_field" }
        XCTAssertEqual(message.map(\.label), ["Your message"], "\(message)")
        let hosts = try hosts("TideStarterScenes")
        defer { hosts.close() }
        for (platform, width, height) in [("iPhone", 402.0, 874.0), ("iPad", 1032, 1376)] {
            for dark in [false, true] {
                let said = "\(platform) \(dark ? "dark" : "light")"
                let variant = Variant("prompt-\(platform)-\(dark)", platform: platform, width: width, height: height, dark: dark)
                let elements = try Captures.capture(hosts, "new-item", store: variant, to: scratch.appendingPathComponent("\(variant.id).png").path).elements
                func field(_ id: String) throws -> Element { try XCTUnwrap(elements.first { $0.id == id }, "\(said): \(elements)") }
                func contrast(_ element: Element) throws -> Double {
                    func rgb(_ hex: String?) throws -> UInt32 { try XCTUnwrap(hex.flatMap { UInt32($0.dropFirst(), radix: 16) }, "\(said): \(element)") }
                    return try TideHost.Pixels.contrast(rgb(element.foreground), rgb(element.background))
                }
                XCTAssertEqual(try ["editor.title-field", "line", "tall", "full", "untitled"].map { try field($0).prompt }, ["Title", "Stock line", "Stock tall", nil, "Stock untitled"], said)
                // The starter's fields are named as VoiceOver reads them, as
                // on the Mac: a vertical field's name is no label on iOS.
                XCTAssertEqual(try ["editor.title-field", "editor.note-field", "untitled"].map { try field($0).label }, ["Title", "Note", "Line"], said)
                for id in ["line", "tall"] { XCTAssertLessThan(try contrast(field(id)), 3, "\(said), \(id)") }
                let title = try contrast(field("editor.title-field"))
                XCTAssertGreaterThanOrEqual(title, 4.5, said)
                print("the starter's prompt, \(said): \(title)")
            }
        }
    }

    /// On an iPhone at accessibility3 a Form's menu `Picker` whose value is
    /// cut in its middle says so, and so does a name broken inside its
    /// words, each squeezed in a row the app sets side by side (a Form's own
    /// row stacks the two at that size, iOS 27.2); at Large neither does, nor
    /// at either size a long title wrapped between its words. Opt in as the
    /// tests above.
    func testAnIPhoneFormsCutPickerValueAndItsNameBrokenInsideAWordSaySo() throws {
        try optIn()
        let copy = try IOSHostTests.copyOfTasks()
        defer { try? FileManager.default.removeItem(at: IOSHostTests.scratch) }
        let screens = copy.appendingPathComponent("Sources/TasksApp/Screens.swift")
        let text = try String(contentsOf: screens, encoding: .utf8)
        let title = "            Text(item.title).font(.title2).accessibilityAddTraits(.isHeader).semantic(TasksID.detailTitle)\n"
        XCTAssertTrue(text.contains(title))
        try text.replacingOccurrences(of: title, with: """
                    Text("Replace the water filter under the kitchen sink").font(.title2).accessibilityIdentifier("long")
                    HStack {
                        Text("Repeats").accessibilityIdentifier("name")
                        Spacer()
                        Picker(selection: .constant("a")) { Text("Every 3 months").tag("a") } label: { Text("Repeats") }
                            .labelsHidden().accessibilityIdentifier("repeats")
                    }
                    Picker(selection: .constant("a")) { Text("Off").tag("a") } label: { Text("Kind") }.accessibilityIdentifier("kind")
                    HStack {
                        Text("Last done").accessibilityIdentifier("last")
                        DatePicker(selection: .constant(Date(timeIntervalSince1970: 1_700_000_000)), displayedComponents: .date) { Text("Last done") }
                            .labelsHidden()
                    }

        """).write(to: screens, atomically: true, encoding: .utf8)
        let scratch = IOSHostTests.scratch.appendingPathComponent("sim")
        let hosts = try leased(copy, scratch)
        defer { hosts.close() }
        func cut(_ textSize: String) throws -> [String] {
            let variant = Variant("iphone-\(textSize)", platform: "iPhone", width: 402, height: 874, textSize: textSize)
            let elements = try Captures.capture(hosts, "detail", store: variant, to: scratch.appendingPathComponent("\(textSize).png").path).elements
            return elements.filter(\.misfits).map(\.id)
        }
        XCTAssertEqual(try cut("accessibility3"), ["repeats", "last"])
        XCTAssertEqual(try cut("large"), [])
    }

    /// On an iPad at accessibility3 a grid's cell, a `Button` whose label is
    /// a ring and a name in 100 pt, one element by `.semantic`, says its name
    /// is broken inside a word, as Kannada's "ಹಸಿ ಮೆಣಸಿನಕಾಯಿ" is there; the
    /// same cell named "Green chilli" does not, as a 2026-12-17 QA trial
    /// saw. At large the Kannada word, 90 pt, fits. The starter's row check
    /// and its trash, each a 44 pt symbol that says a label it does not
    /// draw, are never marked, as 0.1.90 marked them. Opt in as the tests
    /// above.
    func testACellButtonsNameBrokenInsideAWordSaysSoAndAnIconsSaidLabelDoesNot() throws {
        try optIn()
        let copy = try IOSHostTests.copyOfTasks()
        defer { try? FileManager.default.removeItem(at: IOSHostTests.scratch) }
        let screens = copy.appendingPathComponent("Sources/TasksApp/Screens.swift")
        let text = try String(contentsOf: screens, encoding: .utf8)
        let title = "            Text(item.title).font(.title2).accessibilityAddTraits(.isHeader).semantic(TasksID.detailTitle)\n"
        XCTAssertTrue(text.contains(title))
        let cells = [("kn", "ಹಸಿ ಮೆಣಸಿನಕಾಯಿ"), ("en", "Green chilli")].map { id, name in
            """
                            Button {} label: {
                                VStack {
                                    Circle().stroke(lineWidth: 4).frame(width: 44, height: 44)
                                    Text("\(name)").font(.subheadline)
                                    Text("Daily").font(.caption)
                                }.frame(width: 100)
                            }.buttonStyle(.plain).semantic("\(id)")

            """
        }.joined()
        // As templates/app's TickableRow and detail draw them.
        let icons = """
                        Button {} label: {
                            Image(systemName: "circle").imageScale(.large)
                                .frame(minWidth: 44, minHeight: 44, alignment: .leading).contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(Text("Mark “Book the dentist for next week” as done"))
                        .accessibilityValue("Not done").accessibilityAddTraits(.isToggle).semantic("check")
                        Button {} label: {
                            Label { Text("Delete Item") } icon: { Image(systemName: "trash") }
                                .labelStyle(.iconOnly).frame(width: 44, height: 44).contentShape(Rectangle())
                        }.semantic("trash")

        """
        let grid = "            LazyVGrid(columns: [GridItem(.fixed(100)), GridItem(.fixed(100))]) {\n\(cells)\(icons)            }\n"
        try text.replacingOccurrences(of: title, with: grid).write(to: screens, atomically: true, encoding: .utf8)
        let scratch = IOSHostTests.scratch.appendingPathComponent("sim")
        let hosts = try leased(copy, scratch)
        defer { hosts.close() }
        func broken(_ textSize: String) throws -> [String] {
            let variant = Variant("ipad-\(textSize)", platform: "iPad", width: 1032, height: 1376, textSize: textSize)
            let elements = try Captures.capture(hosts, "detail", store: variant, to: scratch.appendingPathComponent("\(textSize).png").path).elements
            let cells = elements.filter { ["kn", "en", "check", "trash"].contains($0.id) }
            XCTAssertEqual(cells.map(\.role), ["button", "button", "toggle", "button"], "\(textSize): \(elements)")
            return cells.filter(\.misfits).map(\.id)
        }
        XCTAssertEqual(try broken("accessibility3"), ["kn"])
        XCTAssertEqual(try broken("large"), [])
    }

    /// A button named by `.accessibilityLabel`, which iOS says in the body's
    /// 17 pt regular, is judged in the font it draws: a boat's name drawn
    /// in footnote bold under its hull, too narrow for the word, is broken
    /// ("Fuglu / r", a 2026-12-20 QA trial of 0.1.152, iPhone at large), its
    /// font footnote's 13 pt bold, drawn semibold; the same name drawn
    /// whole is not, and reads as one it does not rename. Opt in as the
    /// tests above.
    func testAButtonNamedByAccessibilityIsJudgedInTheFontItDraws() throws {
        try optIn()
        let copy = try IOSHostTests.copyOfTasks()
        defer { try? FileManager.default.removeItem(at: IOSHostTests.scratch) }
        let screens = copy.appendingPathComponent("Sources/TasksApp/Screens.swift")
        let text = try String(contentsOf: screens, encoding: .utf8)
        let title = "            Text(item.title).font(.title2).accessibilityAddTraits(.isHeader).semantic(TasksID.detailTitle)\n"
        XCTAssertTrue(text.contains(title))
        let boats = [("narrow", 30, true), ("whole", 100, true), ("said", 100, false)].map { id, width, named in
            """
                        Button {} label: {
                            VStack(spacing: 2) {
                                Canvas { context, size in context.fill(Path(ellipseIn: CGRect(origin: .zero, size: size)), with: .color(.blue)) }
                                    .frame(width: 30, height: 12)
                                Text("Fuglur").font(.footnote.bold()).frame(width: \(width))
                            }.frame(width: 105)
                        }.buttonStyle(.plain)\(named ? ".accessibilityLabel(Text(verbatim: \"Fuglur\"))" : "").semantic("\(id)")

            """
        }.joined()
        try text.replacingOccurrences(of: title, with: boats).write(to: screens, atomically: true, encoding: .utf8)
        let scratch = IOSHostTests.scratch.appendingPathComponent("sim")
        let hosts = try leased(copy, scratch)
        defer { hosts.close() }
        let variant = Variant("iphone-large", platform: "iPhone", width: 402, height: 874, textSize: "large")
        let elements = try Captures.capture(hosts, "detail", store: variant, to: scratch.appendingPathComponent("large.png").path).elements
        let named = elements.filter { ["narrow", "whole", "said"].contains($0.id) }
        XCTAssertEqual(named.map(\.id), ["narrow", "whole", "said"], "\(elements)")
        XCTAssertEqual(named.map(\.broken), [true, nil, nil], "\(named)")
        // iOS draws a text style's bold in its semibold (wght 590), and says
        // so of the label it draws and does not rename.
        XCTAssertEqual(named.map(\.points), [13, 13, 13], "\(named)")
        XCTAssertEqual(named.map(\.weight), ["semibold", "semibold", "semibold"], "\(named)")
    }

    /// A row's button that combines a name in title 3 bold with a line in
    /// subheadline is judged in each text's own font: iOS says the line,
    /// its font set on a `Group` around it, in 17 pt, which it does not
    /// draw, and its name in the 20 pt bold it draws. The name, too wide
    /// for the column beside its 120 pt blade, is broken ("Wüstho / f
    /// chef's / knife", Tij's sidebar row, a QA trial of 0.1.156, iPad at
    /// large), as it was not when every text was read in the least font
    /// drawn, 15 pt; the same row as wide as its words is not. Opt in as
    /// the tests above.
    func testARowCombiningANameAndASmallerLineIsJudgedInEachTextsFont() throws {
        try optIn()
        let copy = try IOSHostTests.copyOfTasks()
        defer { try? FileManager.default.removeItem(at: IOSHostTests.scratch) }
        let screens = copy.appendingPathComponent("Sources/TasksApp/Screens.swift")
        let text = try String(contentsOf: screens, encoding: .utf8)
        let title = "            Text(item.title).font(.title2).accessibilityAddTraits(.isHeader).semantic(TasksID.detailTitle)\n"
        XCTAssertTrue(text.contains(title))
        let rows = [("narrow", 248), ("whole", 500)].map { id, width in
            """
                        Button {} label: {
                            HStack(spacing: 16) {
                                Canvas { context, size in context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(.gray)) }
                                    .frame(width: 120, height: 52)
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(verbatim: "Wüsthof chef's knife").font(.title3.weight(.bold))
                                        .lineLimit(nil).fixedSize(horizontal: false, vertical: true)
                                    Group { Text("Sharpened \\(41) days ago · every \\(30)") }
                                        .font(.subheadline).monospacedDigit().foregroundStyle(.secondary)
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                            }
                            .padding(.horizontal, 17).padding(.vertical, 4)
                            .contentShape(Rectangle())
                            .accessibilityElement(children: .combine)
                        }.buttonStyle(.plain).frame(width: \(width)).semantic("\(id)")

            """
        }.joined()
        try text.replacingOccurrences(of: title, with: rows).write(to: screens, atomically: true, encoding: .utf8)
        let scratch = IOSHostTests.scratch.appendingPathComponent("sim")
        let hosts = try leased(copy, scratch)
        defer { hosts.close() }
        let variant = Variant("ipad-large", platform: "iPad", width: 1032, height: 1376, textSize: "large")
        let elements = try Captures.capture(hosts, "detail", store: variant, to: scratch.appendingPathComponent("large.png").path).elements
        let named = elements.filter { ["narrow", "whole"].contains($0.id) }
        XCTAssertEqual(named.map(\.id), ["narrow", "whole"], "\(elements)")
        XCTAssertEqual(named.map(\.role), ["button", "button"], "\(named)")
        XCTAssertEqual(named.map(\.broken), [true, nil], "\(named)")
    }

    /// On an iPhone a readout combined with its words for VoiceOver keeps
    /// its figure's size beside its words', and a button under a label of its
    /// own its name's, never its chevron's, as on the Mac
    /// (`testAMacReadoutCombinedWithItsWordsKeepsItsFiguresSize`). Opt in as
    /// the tests above.
    func testAReadoutCombinedWithItsWordsKeepsItsFiguresSize() throws {
        try optIn()
        let copy = try IOSHostTests.copyOfTasks()
        defer { try? FileManager.default.removeItem(at: IOSHostTests.scratch) }
        let screens = copy.appendingPathComponent("Sources/TasksApp/Screens.swift")
        let text = try String(contentsOf: screens, encoding: .utf8)
        let title = "            Text(item.title).font(.title2).accessibilityAddTraits(.isHeader).semantic(TasksID.detailTitle)\n"
        XCTAssertTrue(text.contains(title))
        try text.replacingOccurrences(of: title, with: """
                    VStack(alignment: .leading) {
                        Text(verbatim: "5").font(.system(size: 96, weight: .bold))
                        Text(verbatim: "tins to go in").font(.system(size: 17))
                        Text(verbatim: "7 of 12 in the pot").font(.system(size: 15))
                    }.accessibilityElement(children: .combine).semantic("readout")
                    Text(verbatim: "Other Pots").font(.system(size: 15)).semantic("plain")
                    ForEach(["lined", "named"], id: \\.self) { id in
                        Button {} label: {
                            VStack(alignment: .leading) {
                                Text(verbatim: "Grenadine\\u{2060}\\u{00A0}").font(.system(size: 34, weight: .semibold)) + Text(Image(systemName: "chevron.forward")).font(.system(size: 20))
                                if id == "lined" { Text(verbatim: "3 cups left").font(.system(size: 15)) }
                            }
                        }.buttonStyle(.plain).accessibilityLabel(Text(verbatim: "Grenadine")).semantic(id)
                    }

        """).write(to: screens, atomically: true, encoding: .utf8)
        let scratch = IOSHostTests.scratch.appendingPathComponent("sim")
        let hosts = try leased(copy, scratch)
        defer { hosts.close() }
        let variant = Variant("iphone-large", platform: "iPhone", width: 402, height: 874, textSize: "large")
        let elements = try Captures.capture(hosts, "detail", store: variant, to: scratch.appendingPathComponent("large.png").path).elements
        let texts = elements.filter { ["readout", "plain", "lined", "named"].contains($0.id) }
        XCTAssertEqual(texts.map(\.points), [15, 15, 15, 34], "\(elements)")
        XCTAssertEqual(texts.map(\.largest), [96, nil, 34, nil], "\(elements)")
    }

    /// A grid's cell too narrow for its name, a `Button` combining the name,
    /// a smaller grey line and a time, says the name is broken inside a word
    /// whether iOS hyphenates it ("Us-/tad") or draws a letter a line, and
    /// whether it is in view whole or cut by the window's foot; one wrapped
    /// between its words is broken in neither (a 2026-12-20 QA trial of
    /// 0.1.163, iPad at large). Opt in as the tests above.
    func testAGridCellsNameBrokenInTheLinesInViewSaysSoThoughTheWindowsFootCutsIt() throws {
        try optIn()
        let copy = try IOSHostTests.copyOfTasks()
        defer { try? FileManager.default.removeItem(at: IOSHostTests.scratch) }
        let screens = copy.appendingPathComponent("Sources/TasksApp/Screens.swift")
        let text = try String(contentsOf: screens, encoding: .utf8)
        let start = try XCTUnwrap(text.range(of: "        Form {\n            Text(item.title)")), end = try XCTUnwrap(text.range(of: "/// The app's settings."))
        let cells = [("hyphenated", "Ustad Bachal’s turban", 30), ("hyphens", "Dupattas for the Hala shop", 36), ("letters", "Almond border, bedspread", 5), ("spaced", "Ustad Bachal’s turban", 75)]
        func row(_ place: String) -> String {
            "HStack(alignment: .top, spacing: 8) {\n" + cells.map { id, name, width in
                """
                Button {} label: {
                    HStack(spacing: 16) {
                        VStack(alignment: .leading, spacing: 0) {
                            Text(verbatim: "\(name)").font(.body)
                            Text(verbatim: "Dip 1 of 3").font(.subheadline).foregroundStyle(.secondary)
                        }.frame(width: \(width), alignment: .leading).fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 0)
                        Text(verbatim: "14:45").font(.body.monospacedDigit()).fixedSize()
                    }
                    .padding(8).frame(width: 180).contentShape(Rectangle())
                    .accessibilityElement(children: .combine)
                }.buttonStyle(.plain).semantic("\(id).\(place)")

                """
            }.joined() + "}\n"
        }
        let body = "        ScrollView {\n VStack(alignment: .leading, spacing: 0) {\n\(row("whole")).frame(height: 1130, alignment: .top)\n\(row("cut")) } }\n        .navigationTitle(item.title)\n    }\n}\n\n"
        try text.replacingCharacters(in: start.lowerBound..<end.lowerBound, with: body).write(to: screens, atomically: true, encoding: .utf8)
        let scratch = IOSHostTests.scratch.appendingPathComponent("sim")
        let hosts = try leased(copy, scratch)
        defer { hosts.close() }
        let variant = Variant("ipad-large", platform: "iPad", width: 1032, height: 1376, textSize: "large")
        let elements = try Captures.capture(hosts, "detail", store: variant, to: scratch.appendingPathComponent("large.png").path).elements
        let drawn = elements.filter { $0.role == "button" && $0.id.contains(".") }
        XCTAssertEqual(drawn.count, 8, "\(elements)")
        XCTAssertEqual(drawn.filter(\.misfits).map(\.id), ["whole", "cut"].flatMap { place in ["hyphenated", "hyphens", "letters"].map { "\($0).\(place)" } }, "\(drawn)")
    }

    /// On an iPhone a button's name whose last word is joined to a chevron
    /// (U+2060, U+00A0, an image) is broken inside a word only where one of
    /// its words is: neither "Parwan ›" nor "قوس ›" drawn whole on a line
    /// of its own (a 2026-12-24 QA trial of 0.1.220, the iPhone Duo's outer
    /// display, en and fa-AF) is, and a word wider than the line, the
    /// chevron joined to it, is. Its words are read in the 13 pt they are
    /// drawn in, not in the chevron's 11. Opt in as the tests above.
    func testANamesLastWordJoinedToAChevronIsBrokenOnlyWhereItIsDrawnBroken() throws {
        try optIn()
        let copy = try IOSHostTests.copyOfTasks()
        defer { try? FileManager.default.removeItem(at: IOSHostTests.scratch) }
        let screens = copy.appendingPathComponent("Sources/TasksApp/Screens.swift")
        let text = try String(contentsOf: screens, encoding: .utf8)
        let title = "            Text(item.title).font(.title2).accessibilityAddTraits(.isHeader).semantic(TasksID.detailTitle)\n"
        XCTAssertTrue(text.contains(title))
        let names = [("long", "Haji Abdul Rahman’s youngest son and his two cousins from Kart-e Parwan", 85), ("dari", "حبیب · ۲۷ قوس", 60), ("broken", "Haji Parwanzada", 50)]
        try text.replacingOccurrences(of: title, with: names.map { id, name, width in
            """
                        Button {} label: {
                            VStack(alignment: .trailing, spacing: 0) {
                                (Text(verbatim: "\(name)\\u{2060}\\u{00A0}") + Text(Image(systemName: "chevron.forward")).font(.caption2.weight(.semibold))).fontWeight(.semibold)
                                Text(verbatim: "Jan 8")
                                Text(verbatim: "cut 9 m")
                            }
                            .font(.footnote).multilineTextAlignment(.trailing).frame(width: \(width)).fixedSize(horizontal: false, vertical: true)
                        }.buttonStyle(.plain).semantic("\(id)")

            """
        }.joined()).write(to: screens, atomically: true, encoding: .utf8)
        let scratch = IOSHostTests.scratch.appendingPathComponent("sim")
        let hosts = try leased(copy, scratch)
        defer { hosts.close() }
        let variant = Variant("iphone-large", platform: "iPhone", width: 402, height: 874, textSize: "large")
        let elements = try Captures.capture(hosts, "detail", store: variant, to: scratch.appendingPathComponent("large.png").path).elements
        let buttons = elements.filter { element in names.contains { $0.0 == element.id } }
        XCTAssertEqual(buttons.count, 3, "\(elements)")
        XCTAssertEqual(buttons.filter { $0.broken == true }.map(\.id), ["broken"], "\(buttons)")
        XCTAssertEqual(buttons.map(\.points), [13, 13, 13], "a name's words are read in the chevron's font: \(buttons)")
        XCTAssertEqual(buttons.map(\.largest), [nil, nil, nil], "\(buttons)")
    }

    /// On an iPhone at accessibility3 a button whose label is drawn on one
    /// line shorter than its words, "Take Off the S…", says so, prominent,
    /// bordered or plain, as a 2026-12-18 QA trial saw it say nothing; the
    /// same label let wrap whole does not, nor one whose own words end in an
    /// ellipsis. At large each fits. Opt in as the tests above.
    func testAnIPhonesButtonLabelCutWithAnEllipsisSaysSoAndOneWrappedWholeDoesNot() throws {
        try optIn()
        let copy = try IOSHostTests.copyOfTasks()
        defer { try? FileManager.default.removeItem(at: IOSHostTests.scratch) }
        let screens = copy.appendingPathComponent("Sources/TasksApp/Screens.swift")
        let text = try String(contentsOf: screens, encoding: .utf8)
        let title = "            Text(item.title).font(.title2).accessibilityAddTraits(.isHeader).semantic(TasksID.detailTitle)\n"
        XCTAssertTrue(text.contains(title))
        try text.replacingOccurrences(of: title, with: """
                    Button {} label: { Text("Take Off the Stove").lineLimit(1) }.buttonStyle(.borderedProminent).controlSize(.large).semantic("prominent")
                    Button {} label: { Text("Take Off the Stove").lineLimit(1) }.buttonStyle(.bordered).semantic("bordered")
                    Button {} label: { Text("Take Off the Stove").lineLimit(1) }.frame(width: 300, alignment: .leading).semantic("plain")
                    Button {} label: { Text("Take Off the Stove").multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true) }
                        .buttonStyle(.borderedProminent).controlSize(.large).semantic("wrapped")
                    Button {} label: { Text("More…") }.buttonStyle(.bordered).semantic("more")

        """).write(to: screens, atomically: true, encoding: .utf8)
        let scratch = IOSHostTests.scratch.appendingPathComponent("sim")
        let hosts = try leased(copy, scratch)
        defer { hosts.close() }
        func cut(_ textSize: String) throws -> [String] {
            let variant = Variant("iphone-\(textSize)", platform: "iPhone", width: 402, height: 874, textSize: textSize)
            let elements = try Captures.capture(hosts, "detail", store: variant, to: scratch.appendingPathComponent("\(textSize).png").path).elements
            let buttons = elements.filter { ["prominent", "bordered", "plain", "wrapped", "more"].contains($0.id) }
            XCTAssertEqual(buttons.map(\.role), Array(repeating: "button", count: 5), "\(textSize): \(elements)")
            return buttons.filter(\.misfits).map(\.id)
        }
        XCTAssertEqual(try cut("accessibility3"), ["prominent", "bordered", "plain"])
        XCTAssertEqual(try cut("large"), [])
    }

    /// On an iPhone a bar's title and an empty field's prompt cut with an
    /// ellipsis say so, large or inline, of a field of one line or of a
    /// vertical axis; the same whole do not, nor a title iOS shrinks to fit.
    /// Opt in as the tests above.
    func testAnIPhonesCutTitleAndPromptSaySoAndOnesWholeOrShrunkDoNot() throws {
        try optIn()
        let copy = try IOSHostTests.copyOfTasks()
        defer { try? FileManager.default.removeItem(at: IOSHostTests.scratch) }
        let screens = copy.appendingPathComponent("Sources/TasksApp/Screens.swift")
        var text = try String(contentsOf: screens, encoding: .utf8)
        let prompt = "Who drew it with you, where the line closes"
        for (old, new) in [
            ("            Text(item.title).font(.title2).accessibilityAddTraits(.isHeader).semantic(TasksID.detailTitle)\n", """
                        TextField("Line", text: .constant(""), prompt: Text("\(prompt)")).accessibilityIdentifier("line")
                        TextField("Tall", text: .constant(""), prompt: Text("\(prompt)"), axis: .vertical).accessibilityIdentifier("tall")
                        TextField("Short", text: .constant(""), prompt: Text("Name"), axis: .vertical).accessibilityIdentifier("short")

            """),
            (".navigationTitle(item.title)", ".navigationTitle(\"December 2026\")"),
            (".navigationTitle(\"Settings\")", ".navigationTitle(\"\(prompt)\").navigationBarTitleDisplayMode(.inline)"),
        ] {
            XCTAssertTrue(text.contains(old), old)
            text = text.replacingOccurrences(of: old, with: new)
        }
        try text.write(to: screens, atomically: true, encoding: .utf8)
        let scratch = IOSHostTests.scratch.appendingPathComponent("sim")
        let hosts = try leased(copy, scratch)
        defer { hosts.close() }
        func cut(_ scenario: String, _ textSize: String, _ width: Double) throws -> Set<String> {
            let variant = Variant("\(scenario)-\(textSize)-\(Int(width))", platform: "iPhone", width: width, height: 874, textSize: textSize)
            let elements = try Captures.capture(hosts, scenario, store: variant, to: scratch.appendingPathComponent("\(variant.id).png").path).elements
            XCTAssertTrue(elements.contains { $0.id == "navigation-title" }, "\(variant.id): \(elements)")
            return Set(elements.filter(\.misfits).map(\.id))
        }
        XCTAssertEqual(try cut("detail", "large", 402), [])
        XCTAssertEqual(try cut("detail", "large", 320), ["line", "tall"])
        XCTAssertEqual(try cut("detail", "accessibility3", 402), ["navigation-title", "tall"], "a field of one line shrinks its prompt")
        XCTAssertEqual(try cut("detail", "accessibility3", 320), ["navigation-title", "line", "tall"])
        XCTAssertEqual(try cut("detail", "accessibility3", 424), ["tall"], "the title, 391 pt, is tightened into 384")
        XCTAssertEqual(try cut("settings", "large", 402), ["navigation-title"], "inline")
        XCTAssertEqual(try cut("settings", "large", 440), [], "inline")
    }

    /// A sheet's inline title half a point short of its words, between two
    /// buttons of its bar, is drawn "Count Tonig…" and says so; the same
    /// title whole on a wider iPhone does not (Khipu, a QA trial of 0.1.186,
    /// iPhone Duo's outer display at large). Opt in as the tests above.
    func testASheetsTitleHalfAPointShortOfItsWordsSaysSoAndOneWholeDoesNot() throws {
        try optIn()
        let copy = try IOSHostTests.copyOfTasks()
        defer { try? FileManager.default.removeItem(at: IOSHostTests.scratch) }
        let screens = copy.appendingPathComponent("Sources/TasksApp/Screens.swift")
        var text = try String(contentsOf: screens, encoding: .utf8)
        for (old, new) in [
            (".navigationTitle(\"New Task\")", ".navigationTitle(\"Count Tonight\").navigationBarTitleDisplayMode(.inline)"),
            ("label: { Text(\"Done\") }", "label: { Text(\"Tie the Knots\") }.buttonStyle(.borderedProminent)"),
        ] {
            XCTAssertTrue(text.contains(old), old)
            text = text.replacingOccurrences(of: old, with: new)
        }
        try text.write(to: screens, atomically: true, encoding: .utf8)
        let scratch = IOSHostTests.scratch.appendingPathComponent("sim")
        let hosts = try leased(copy, scratch)
        defer { hosts.close() }
        func title(_ variant: Variant) throws -> Element {
            let elements = try Captures.capture(hosts, "compose", store: variant, to: scratch.appendingPathComponent("\(variant.id).png").path).elements
            return try XCTUnwrap(elements.first { $0.label == "Count Tonight" }, "\(elements)")
        }
        let short = try title(Variant("outer", platform: "iPhone Duo", width: 466, height: 678))
        XCTAssertEqual(short.frame[2], 111.5, "half a point short: \(short)")
        XCTAssertTrue(short.truncated, "\(short)")
        let whole = try title(Variant("iphone", platform: "iPhone", width: 402, height: 874))
        XCTAssertFalse(whole.truncated, "\(whole)")
    }

    /// On an iPad at accessibility3 a `LabeledContent`'s label cut with an
    /// ellipsis says so, as does one cut in its middle and a field held to
    /// one line its words do not fit, of a vertical axis or not; the same label
    /// whole or wrapped does not, nor does a text drawn whole though its
    /// label's words in its font are wider than it: one read by another
    /// name, tracked, narrower, scaled, or holding a symbol, nor a numeral
    /// drawing "0" in 160 pt and saying "0 lengths" (Krog, a 2026-12-19 QA
    /// trial), nor a "66" labelled "67-manta 66". Opt in as the tests above.
    func testAnIPadFormsCutLabelSaysSoAndNoTextDrawnWholeDoes() throws {
        try optIn()
        let copy = try IOSHostTests.copyOfTasks()
        defer { try? FileManager.default.removeItem(at: IOSHostTests.scratch) }
        let screens = copy.appendingPathComponent("Sources/TasksApp/Screens.swift")
        let text = try String(contentsOf: screens, encoding: .utf8)
        let title = "            Text(item.title).font(.title2).accessibilityAddTraits(.isHeader).semantic(TasksID.detailTitle)\n"
        XCTAssertTrue(text.contains(title))
        try text.replacingOccurrences(of: title, with: """
                    Group {
                        LabeledContent { TextField("Maker", text: .constant("Marlow & Finch"), axis: .vertical).multilineTextAlignment(.trailing) }
                            label: { Text("Κατασκευαστής").accessibilityIdentifier("cut") }
                            .frame(width: 520)
                        LabeledContent { Text("Marlow & Finch") } label: { Text("Κατασκευαστής").accessibilityIdentifier("whole") }
                        HStack { Text("limited to a single line").lineLimit(1).truncationMode(.middle).accessibilityIdentifier("middle").frame(width: 300); Spacer(); Text("z") }
                        HStack { Text("Left in the Bottle").accessibilityIdentifier("wrapped").frame(width: 250); Spacer(); Text("z") }
                    }
                    Group {
                        HStack { Text("3/4").accessibilityLabel(Text("3 of 4 done")).accessibilityIdentifier("renamed"); Spacer(); Text("z") }
                        HStack { Text(verbatim: "66").font(.system(size: 80, weight: .bold)).contentTransition(.numericText(value: 66)).accessibilityLabel(Text(verbatim: "67-manta 66")).accessibilityIdentifier("figure"); Spacer(); Text("z") }
                        HStack { Text("Tracked closely").tracking(-2).accessibilityIdentifier("tracked"); Spacer(); Text("z") }
                        HStack { Text("Compressed").fontWidth(.compressed).accessibilityIdentifier("compressed"); Spacer(); Text("z") }
                        HStack { Text("Scaled down to fit").lineLimit(1).minimumScaleFactor(0.3).accessibilityIdentifier("scaled").frame(width: 290); Spacer(); Text("z") }
                        HStack { Text("\\(Image(systemName: "star")) Star").accessibilityIdentifier("symbol"); Spacer(); Text("z") }
                    }
                    Group {
                        HStack { TextField("Pen", text: .constant("Black piston filler"), axis: .vertical).lineLimit(1).accessibilityIdentifier("line").frame(width: 200); Spacer() }
                        HStack { TextField("Pen", text: .constant("Black piston"), axis: .vertical).accessibilityIdentifier("lines").frame(width: 200); Spacer() }
                        HStack { TextField("Pen", text: .constant("Black piston filler")).accessibilityIdentifier("scrolls").frame(width: 200); Spacer() }
                        HStack {
                            Text(verbatim: "0").font(.system(size: 160, weight: .bold, design: .rounded)).monospacedDigit().minimumScaleFactor(0.5).lineLimit(1)
                                .contentTransition(.numericText(value: 0)).accessibilityLabel(Text("0 lengths")).accessibilityIdentifier("numeral")
                            Spacer()
                            Text("z")
                        }
                    }

        """).write(to: screens, atomically: true, encoding: .utf8)
        let scratch = IOSHostTests.scratch.appendingPathComponent("sim")
        let hosts = try leased(copy, scratch)
        defer { hosts.close() }
        let variant = Variant("ipad", platform: "iPad", width: 1032, height: 1376, textSize: "accessibility3")
        let elements = try Captures.capture(hosts, "detail", store: variant, to: scratch.appendingPathComponent("cut.png").path).elements
        XCTAssertTrue(elements.contains { $0.id == "numeral" }, "the last of them is captured: \(elements)")
        XCTAssertEqual(elements.first { $0.id == "figure" }?.text, "67-manta 66", "\(elements)")
        XCTAssertEqual(elements.filter(\.misfits).map(\.id), ["cut", "middle", "line", "scrolls"], "\(elements)")
    }

    /// A Form taller than an iPhone's screen at accessibility3 says what its
    /// capture leaves out, and at Large, where it fits, nothing; a scenario
    /// scrolled to its last row draws the rest, where a menu `Picker`'s cut
    /// value says so. Opt in as the tests above.
    func testAFormsLowerHalfIsNamedAndCapturedWhereItsCutPickerSaysSo() throws {
        try optIn()
        let copy = try IOSHostTests.copyOfTasks()
        defer { try? FileManager.default.removeItem(at: IOSHostTests.scratch) }
        func edit(_ file: String, _ edits: [(String, String)]) throws {
            let url = copy.appendingPathComponent("Sources/TasksApp/\(file)")
            var text = try String(contentsOf: url, encoding: .utf8)
            for (old, new) in edits {
                XCTAssertTrue(text.contains(old), old)
                text = text.replacingOccurrences(of: old, with: new)
            }
            try text.write(to: url, atomically: true, encoding: .utf8)
        }
        try edit("Screens.swift", [
            ("        Form {\n            Text(item.title)", "        ScrollViewReader { proxy in Form {\n            Text(item.title)"),
            ("                .semantic(TasksID.delete)\n        }\n        .formStyle(.grouped)\n", """
                            .semantic(TasksID.delete)
                        ForEach(0..<15) { Text("Filter \\($0)") }
                        Section("Details") {
                            HStack {
                                Text("Repeats")
                                Spacer()
                                Picker(selection: .constant("a")) { Text("Every 3 months").tag("a") } label: { Text("Repeats") }
                                    .labelsHidden().accessibilityIdentifier("repeats")
                            }
                            TextField("Notes", text: .constant("One\\nTwo\\nThree"), axis: .vertical).semantic("notes")
                        }
                    }
                    .scrolls(proxy)
                    .formStyle(.grouped) }

            """),
        ])
        try edit("Tasks.swift", [("                SemanticItem(TasksID.delete, role: \"button\", label: \"Delete\"),\n", """
                            SemanticItem(TasksID.delete, role: "button", label: "Delete"),
                            SemanticItem("notes", role: "field", label: "Notes"),

            """)])
        try edit("Scenarios.swift", [("        Scenario(\n            \"complete-task\",", """
                    Scenario(
                        "detail-end", "A task opened, its end", state: TasksState(path: [.detail("task-groceries")], list: .loaded(sample)),
                        fixtures: loadsSample, scroll: "notes"
                    ),
                    Scenario(
                        "complete-task",
            """)])
        let scratch = IOSHostTests.scratch.appendingPathComponent("sim")
        let hosts = try leased(copy, scratch)
        defer { hosts.close() }
        func drawn(_ scenario: String, _ textSize: String) throws -> Capture {
            let variant = Variant("iphone-\(textSize)", platform: "iPhone", width: 402, height: 874, textSize: textSize)
            return try Captures.capture(hosts, scenario, store: variant, to: scratch.appendingPathComponent("\(scenario)-\(textSize).png").path)
        }
        XCTAssertNil(try drawn("settings", "large").beyond, "it fits")
        let top = try drawn("detail", "accessibility3"), end = try drawn("detail-end", "accessibility3")
        let left = try XCTUnwrap(top.beyond), rest = try XCTUnwrap(end.beyond)
        XCTAssertEqual(left.above, 0)
        XCTAssertGreaterThan(left.below, 100)
        XCTAssertFalse(top.elements.contains { $0.id == "repeats" }, "\(top.elements)")
        XCTAssertEqual(rest.below, 0, "\(rest)")
        XCTAssertGreaterThan(rest.above, 100)
        XCTAssertEqual(end.elements.filter(\.misfits).map(\.id), ["repeats"], "\(end.elements)")
        XCTAssertEqual(Captures.failing(hosts.catalog, [end]), [:])
        let notes = try XCTUnwrap(end.elements.first { $0.id == "notes" }).frame
        XCTAssertLessThan(notes[1] + notes[3], 874, "its elements are read where its frame draws them")
    }

    /// A Form under a drawing, scrolled to its end: its rows scrolled out of
    /// it are drawn nowhere and read nowhere, though they would lie on the
    /// drawing, whose buttons keep their own role and words; what it shows is
    /// read. Opt in as the tests above.
    func testRowsScrolledOutOfAFormUnderADrawingAreNoneOfItsCapture() throws {
        try optIn()
        let copy = try IOSHostTests.copyOfTasks()
        defer { try? FileManager.default.removeItem(at: IOSHostTests.scratch) }
        func edit(_ file: String, _ old: String, _ new: String) throws {
            let url = copy.appendingPathComponent("Sources/TasksApp/\(file)")
            let text = try String(contentsOf: url, encoding: .utf8)
            XCTAssertTrue(text.contains(old), old)
            try text.replacingOccurrences(of: old, with: new).write(to: url, atomically: true, encoding: .utf8)
        }
        try edit("Screens.swift", "    public var body: some View {\n        Form {\n            Text(item.title)", """
            public var body: some View {
                VStack(spacing: 0) {
                    Grid(horizontalSpacing: 0, verticalSpacing: 0) {
                        ForEach(1..<9) { row in
                            GridRow {
                                ForEach(1..<9) { block in
                                    Button {} label: { Rectangle().fill(.gray).frame(width: 60, height: 60) }
                                        .buttonStyle(.plain).accessibilityLabel(Text(verbatim: "Row \\(row), Block \\(block)"))
                                        .accessibilityIdentifier("block-\\(row)-\\(block)")
                                }
                            }
                        }
                    }
                    ScrollViewReader { proxy in
                        Form {
                            TextField("Title", text: .constant("Winter Quilt")).accessibilityIdentifier("title-field")
                            Text(verbatim: "Blocks Across").accessibilityIdentifier("across")
                            ForEach(0..<10) { Text(verbatim: "Setting \\($0)") }
                            TextField("Notes", text: .constant("For Noor")).semantic("notes")
                        }
                        .scrolls(proxy)
                    }
                }
            }

            private var plain: some View {
                Form {
                    Text(item.title)
        """)
        try edit("Tasks.swift", "                SemanticItem(TasksID.delete, role: \"button\", label: \"Delete\"),\n",
                 "                SemanticItem(TasksID.delete, role: \"button\", label: \"Delete\"),\n                SemanticItem(\"notes\", role: \"field\", label: \"Notes\"),\n")
        try edit("Scenarios.swift", "        Scenario(\n            \"complete-task\",", """
                Scenario(
                    "detail-end", "A task opened, its end", state: TasksState(path: [.detail("task-groceries")], list: .loaded(sample)),
                    fixtures: loadsSample, scroll: "notes"
                ),
                Scenario(
                    "complete-task",
        """)
        let scratch = IOSHostTests.scratch.appendingPathComponent("sim")
        let hosts = try leased(copy, scratch)
        defer { hosts.close() }
        let variant = Variant("ipad", platform: "iPad", width: 1032, height: 1376, textSize: "accessibility3")
        let drawn = try Captures.capture(hosts, "detail-end", store: variant, to: scratch.appendingPathComponent("end.png").path)
        XCTAssertGreaterThan(try XCTUnwrap(drawn.beyond).above, 100)
        XCTAssertEqual(drawn.beyond?.below, 0)
        for gone in ["title-field", "across"] { XCTAssertFalse(drawn.elements.contains { $0.id == gone }, "\(gone): \(drawn.elements)") }
        XCTAssertEqual(drawn.elements.first { $0.id == "notes" }?.text, "For Noor", "what it shows is read: \(drawn.elements)")
        let blocks = drawn.elements.filter { $0.id.hasPrefix("block-") }
        XCTAssertEqual(blocks.count, 64)
        for block in blocks {
            let at = block.id.split(separator: "-")
            XCTAssertEqual([block.role, block.label, block.text], ["button", "Row \(at[1]), Block \(at[2])", nil], block.id)
        }
    }

    /// A half-height sheet over a colored screen, its Form scrolled to the
    /// end, has the color of its own ground, a token's in light and the
    /// app's own in dark, never that of the dimmed screen its round corners
    /// show: a picture scrolled under its bar left those alone to read (a QA
    /// trial of 0.1.205). Every text wholly below its bar has its colors,
    /// right to left too, where its bar lies a rounding error outside it (a
    /// QA trial of 0.1.208). Opt in as the tests above.
    func testAHalfHeightSheetScrolledToItsEndHasItsOwnGroundsColor() throws {
        try optIn()
        let copy = try IOSHostTests.copyOfTasks()
        defer { try? FileManager.default.removeItem(at: IOSHostTests.scratch) }
        func edit(_ file: String, _ old: String, _ new: String) throws {
            let url = copy.appendingPathComponent("Sources/TasksApp/\(file)")
            let text = try String(contentsOf: url, encoding: .utf8)
            XCTAssertTrue(text.contains(old), old)
            try text.replacingOccurrences(of: old, with: new).write(to: url, atomically: true, encoding: .utf8)
        }
        try edit("Screens.swift", "    public var body: some View {\n        Form {\n            Text(item.title)", """
            @Environment(\\.colorScheme) private var scheme

            public var body: some View {
                Color(red: 0.8, green: 0.5, blue: 0.1).ignoresSafeArea().sheet(isPresented: .constant(true)) {
                    NavigationStack {
                        ScrollViewReader { proxy in
                            Form {
                                Section { Color.green.frame(height: 200).listRowInsets(EdgeInsets()).accessibilityElement().accessibilityLabel(Text(verbatim: "Cones")).accessibilityAddTraits(.isImage) }
                                Section { ForEach(0..<4) { Text(verbatim: "Setting \\($0)") } }
                                Section { TextField("Notes", text: .constant("For Noor")).semantic("notes") } header: { Text(verbatim: "Note") }
                            }
                            .scrolls(proxy)
                        }
                        .scrollContentBackground(.hidden)
                        .navigationTitle(Text(verbatim: "Grandad")).navigationBarTitleDisplayMode(.inline)
                    }
                    .presentationDetents([.medium])
                    .presentationBackground(scheme == .dark ? Color(red: 0.4, green: 0.2, blue: 0.6) : Color(red: 0.949, green: 0.949, blue: 0.969))
                }
            }

            private var plain: some View {
                Form {
                    Text(item.title)
        """)
        try edit("Tasks.swift", "                SemanticItem(TasksID.delete, role: \"button\", label: \"Delete\"),\n",
                 "                SemanticItem(TasksID.delete, role: \"button\", label: \"Delete\"),\n                SemanticItem(\"notes\", role: \"field\", label: \"Notes\"),\n")
        try edit("Scenarios.swift", "        Scenario(\n            \"complete-task\",", """
                Scenario(
                    "detail-end", "A task opened, its end", state: TasksState(path: [.detail("task-groceries")], list: .loaded(sample)),
                    fixtures: loadsSample, scroll: "notes"
                ),
                Scenario(
                    "complete-task",
        """)
        let scratch = IOSHostTests.scratch.appendingPathComponent("sim")
        let hosts = try leased(copy, scratch)
        defer { hosts.close() }
        for (scheme, ground) in [("light", "#F2F2F7"), ("dark", "#663399")] {
            for (scenario, locale) in [("detail", "en"), ("detail-end", "en"), ("detail", "ar-EG"), ("detail-end", "ar-EG")] {
                let said = "\(scenario), \(locale), \(scheme)"
                let variant = Variant("iphone-\(scheme)-\(locale)", platform: "iPhone", width: 393, height: 852, dark: scheme == "dark", locale: locale)
                let drawn = try Captures.capture(hosts, scenario, store: variant, to: scratch.appendingPathComponent("\(scenario)-\(scheme)-\(locale).png").path)
                let sheet = try XCTUnwrap(drawn.elements.first { $0.role == "container" }, "\(drawn.elements)")
                XCTAssertGreaterThan(sheet.frame[1], 300, "half the screen's height: \(sheet)")
                XCTAssertEqual(sheet.background, ground, "\(said): \(drawn.elements)")
                let bar = try XCTUnwrap(drawn.elements.first { $0.role == "toolbar" }, said).frame
                let texts = drawn.elements.filter { $0.role == "text" && $0.frame[1] >= bar[1] + bar[3] && $0.frame[1] + $0.frame[3] <= sheet.frame[1] + sheet.frame[3] }
                XCTAssertGreaterThan(texts.count, 1, said)
                for text in texts { XCTAssertTrue(text.foreground != nil && text.background != nil, "\(said): \(text)") }
            }
        }
    }

    /// A Form whose notes field lies past the foot of iPhone Duo's outer
    /// display at accessibility3: the List keeps its row in a hidden cell
    /// laid over the rows above (iOS 27.2), which is drawn nowhere, so the
    /// button and the header there are no field and hold none of its text,
    /// as plant-care's Watered Today did in the benchmark. Opt in as the
    /// tests above.
    func testAFieldInAHiddenCellOfAFormIsNoneOfTheRowsItLiesOver() throws {
        try optIn()
        let copy = try IOSHostTests.copyOfTasks()
        defer { try? FileManager.default.removeItem(at: IOSHostTests.scratch) }
        let screens = copy.appendingPathComponent("Sources/TasksApp/Screens.swift")
        let text = try String(contentsOf: screens, encoding: .utf8)
        let old = "        Form {\n            Text(item.title).font(.title2)"
        XCTAssertTrue(text.contains(old), old)
        try text.replacingOccurrences(of: old, with: """
                Form {
                    Section {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(verbatim: "Due today").font(.title2.weight(.semibold))
                            Text(verbatim: "Living room · watered 7 days ago").foregroundStyle(.secondary)
                        }
                        Button {} label: {
                            Label { Text(verbatim: "Watered Today") } icon: { Image(systemName: "drop.fill") }.frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.borderedProminent).controlSize(.large).accessibilityIdentifier("water")
                    }
                    Section {
                        Stepper(value: .constant(7), in: 1...60) { Text(verbatim: "Every 7 days") }
                    } header: {
                        Text(verbatim: "Watering")
                    }
                    Section {
                        TextField(text: .constant("Likes a soak, then let the top few centimetres dry out."), axis: .vertical) { Text(verbatim: "Note") }
                            .lineLimit(3...).accessibilityIdentifier("note")
                    } header: {
                        Text(verbatim: "Note")
                    }
                }
                .navigationTitle(item.title)
            }

            private var plain: some View {
        \(old)
        """).write(to: screens, atomically: true, encoding: .utf8)
        let scratch = IOSHostTests.scratch.appendingPathComponent("sim")
        let hosts = try leased(copy, scratch)
        defer { hosts.close() }
        let outer = Variant("iphone-duo-outer-light", platform: "iPhone Duo", width: 466, height: 678, textSize: "accessibility3")
        let drawn = try Captures.capture(hosts, "detail", store: outer, to: scratch.appendingPathComponent("outer.png").path)
        let water = try XCTUnwrap(drawn.elements.first { $0.id == "water" }, "\(drawn.elements)")
        XCTAssertEqual([water.role, water.label, water.text], ["button", "Watered Today", nil], "\(water)")
        XCTAssertFalse(water.multiline, "\(water)")
        let fields = drawn.elements.filter { $0.role == "text_field" }
        XCTAssertTrue(fields.allSatisfy { $0.id == "note" }, "only the note's own field: \(drawn.elements)")
        XCTAssertFalse(drawn.elements.contains { $0.id != "note" && $0.text?.hasPrefix("Likes a soak") == true }, "\(drawn.elements)")
    }

    /// A Form's last row more than a screen below the fold, which iOS has
    /// not made, is told apart from a screen drawn without it, and a scenario
    /// scrolled to it shows it. An ID no view carries fails in both. Opt in
    /// as the tests above.
    func testAFormsRowIOSHasNotMadeIsNotToldUndrawn() throws {
        try optIn()
        let copy = try IOSHostTests.copyOfTasks()
        defer { try? FileManager.default.removeItem(at: IOSHostTests.scratch) }
        for (file, old, new) in [
            ("Screens.swift", "        Form {\n            Text(item.title).font(.title2)", """
                    ScrollViewReader { proxy in Form {
                        ForEach(0..<60) { Text(verbatim: "Row \\($0)") }
                        Text(verbatim: "The last").semantic("last")
                        Text(item.title).font(.title2)
            """),
            ("Screens.swift", "        .navigationTitle(item.title)", "        .scrolls(proxy) }.navigationTitle(item.title)"),
            ("Scenarios.swift", "expect: [.screen(\"detail\"), .shows(TasksID.toggle)]\n        ),", """
                expect: [.shows("last")]
                    ),
                    Scenario(
                        "detail-end", "A task opened, its end", state: TasksState(path: [.detail("task-groceries")], list: .loaded(sample)),
                        fixtures: loadsSample, expect: [.shows("last"), .shows("nowhere")], scroll: "last"
                    ),
            """),
        ] {
            let url = copy.appendingPathComponent("Sources/TasksApp/\(file)")
            let text = try String(contentsOf: url, encoding: .utf8)
            XCTAssertTrue(text.contains(old), old)
            try text.replacingOccurrences(of: old, with: new).write(to: url, atomically: true, encoding: .utf8)
        }
        let scratch = IOSHostTests.scratch.appendingPathComponent("sim")
        let hosts = try leased(copy, scratch)
        defer { hosts.close() }
        let phone = Variant("iphone", platform: "iPhone", width: 402, height: 874)
        func drawn(_ scenario: String) throws -> Capture {
            try Captures.capture(hosts, scenario, store: phone, to: scratch.appendingPathComponent("\(scenario).png").path)
        }
        let top = try drawn("detail"), end = try drawn("detail-end")
        XCTAssertGreaterThan(try XCTUnwrap(top.beyond).below, 874)
        XCTAssertEqual(top.past?.contains("last"), false, "iOS made it: \(String(describing: top.past))")
        XCTAssertTrue(end.elements.contains { $0.id == "last" }, "\(end.elements)")
        func unshown(_ capture: Capture) -> [String] {
            Captures.unshown(hosts.catalog, [capture]).flatMap { found in found.ids.map { "\($0): \(found.cause)" } }
        }
        XCTAssertEqual(unshown(top), ["last: unmade"])
        XCTAssertEqual(unshown(end), ["nowhere: unmade"])
    }

    /// The starter's iPad sidebar, as drawn: one colour with items and with
    /// none, 280 pt at Large, and at accessibility3 the 420 its code
    /// asks for, so a long name stays whole, as tall as a short one. The
    /// frame and the elements are of one layout: the sidebar's edge is drawn
    /// where its element ends, left to right and right to left, and the
    /// opened item's rows are a readable column centred beside it, not under
    /// its glass. Opt in as the tests above.
    func testTheStartersIPadSidebarKeepsItsColorAndDrawsTheWidthItAsksFor() throws {
        try optIn()
        let starter = IOSHost.runtimePackage.deletingLastPathComponent().appendingPathComponent("templates/app")
        let copy = try IOSHostTests.copy(of: starter)
        defer { try? FileManager.default.removeItem(at: IOSHostTests.scratch) }
        let sample = copy.appendingPathComponent("Sources/TideStarterApp/Sample.swift")
        var text = try String(contentsOf: sample, encoding: .utf8)
        for (old, new) in [("Return the library books", "Huehuetenango"), ("Buy oat milk, eggs and coffee beans", "Tea")] {
            XCTAssertTrue(text.contains(old), old)
            text = text.replacingOccurrences(of: old, with: new)
        }
        try text.write(to: sample, atomically: true, encoding: .utf8)
        let scratch = IOSHostTests.scratch.appendingPathComponent("sim")
        let hosts = try SimulatorHosts { device in
            try Simulator.leased(device) { simulator in
                try IOSHost(package: copy, product: "TideStarterScenes", scratch: scratch.appendingPathComponent(device), simulator: simulator)
            }
        }
        defer { hosts.close() }
        func elements(_ scenario: String, dark: Bool = false, textSize: String = "large") throws -> [Element] {
            let iPad = Variant("ipad", platform: "iPad", width: 1032, height: 1376, dark: dark, textSize: textSize)
            return try Captures.capture(hosts, scenario, store: iPad, to: scratch.appendingPathComponent("\(scenario).png").path).elements
        }
        func sidebar(_ elements: [Element]) throws -> Element { try XCTUnwrap(elements.first { $0.role == "sidebar" }, "\(elements)") }
        for (locale, textSize, width) in [("en", "large", 280.0), ("en", "accessibility3", 420), ("fa", "large", 280), ("fa", "accessibility3", 420)] {
            for scenario in ["list-loaded", "list-empty", "detail"] {
                let iPad = Variant("ipad", platform: "iPad", width: 1032, height: 1376, textSize: textSize, locale: locale)
                let path = scratch.appendingPathComponent("edge.png").path
                let shown = try Captures.capture(hosts, scenario, store: iPad, to: path).elements
                let read = try sidebar(shown).frame
                // A row of points near the window's foot, under every
                // scenario's text, from the sidebar's side: the color
                // changes most at the sidebar's edge.
                let across = try Pixels(path).within(x: 0, y: 1300, width: 1032, height: 0.5)
                let points = locale == "fa" ? across.reversed() : across
                let change = zip(points, points.dropFirst()).map { max(abs($0.red - $1.red), abs($0.green - $1.green), abs($0.blue - $1.blue)) }
                let drawn = try XCTUnwrap(change.indices.max { change[$0] < change[$1] }) + 1
                let said = "\(scenario) \(locale) \(textSize)"
                XCTAssertEqual(read[2], width, "read: \(said)")
                XCTAssertEqual(Double(drawn) / 2, read[2], accuracy: 1, "drawn: \(said)")
                guard scenario == "detail", let field = shown.first(where: { $0.id == "detail.note" })?.frame else { continue }
                // The opened item's note's row, the narrowest box around it:
                // 552 pt wide (`ItemDetailScreen.readable`), centred in what the sidebar leaves.
                let row = try XCTUnwrap(shown.filter { box in
                    box.role == "container" && box.frame[0] <= field[0] && box.frame[0] + box.frame[2] >= field[0] + field[2]
                        && box.frame[1] <= field[1] && box.frame[1] + box.frame[3] >= field[1] + field[3]
                }.map(\.frame).min { $0[2] < $1[2] }, "\(shown)")
                XCTAssertEqual(row[2], 552, accuracy: 1, "the row: \(said)")
                XCTAssertEqual(row[0], (locale == "fa" ? 0 : width) + (1032 - width - 552) / 2, accuracy: 1, "the row: \(said)")
            }
        }
        for dark in [false, true] {
            // The glass at the column's foot, under any row: no element's
            // `background` (see the next test).
            func glass(_ scenario: String) throws -> String? {
                let png = try Data(contentsOf: scratch.appendingPathComponent("\(scenario).png"))
                return try XCTUnwrap(TideHost.Pixels(png, scale: 2)).dominant(in: CGRect(x: 0, y: 1100, width: 280, height: 200), excluding: [])
            }
            let loaded = try sidebar(elements("list-loaded", dark: dark)), empty = try sidebar(elements("list-empty", dark: dark))
            XCTAssertNotNil(try glass("list-loaded"))
            XCTAssertEqual(try glass("list-empty"), try glass("list-loaded"), dark ? "dark" : "light")
            XCTAssertEqual([loaded.frame[2], empty.frame[2]], [280, 280])
        }
        // The editor's sheet is drawn over the split view every time, its
        // title's field in it, nothing added to the list before its Add.
        for _ in 0..<5 {
            let editing = try elements("new-item")
            XCTAssertNil(editing.first { $0.role == "sidebar" }, "the sheet covers it: \(editing)")
            XCTAssertNotNil(editing.first { $0.id == "editor.title-field" }, "\(editing)")
            XCTAssertNil(editing.first { $0.id == "item-1" })
        }
        // A check says done or not done whatever row is open, and is a mark,
        // no action, however many are filled.
        for scenario in ["detail", "list-loaded"] {
            let shown = try elements(scenario)
            let checks = ["item-first.check", "item-second.check"].map { id in shown.first { $0.id == id } }
            XCTAssertEqual(checks.map { $0?.value }, ["Not done", "Done"], scenario)
            XCTAssertEqual(checks.map { $0?.role }, ["toggle", "toggle"], scenario)
            XCTAssertEqual(checks.map { $0?.selected }, [scenario == "detail", false], "\(scenario): the List's, of the opened row")
        }
        XCTAssertEqual(try elements("list-many", textSize: "accessibility3").filter(\.prominent).map(\.id), [])
        XCTAssertEqual(try elements("list-many").filter(\.prominent).map(\.id), [])
        let large = try elements("detail", textSize: "accessibility3")
        XCTAssertEqual(try sidebar(large).frame[2], 420)
        let long = try XCTUnwrap(large.first { $0.id == "item-second" }), short = try XCTUnwrap(large.first { $0.id == "item-third" })
        XCTAssertEqual(long.frame[3], short.frame[3], "Huehuetenango on one line: \(long) against \(short)")
    }

    /// An iPad capture shows nothing of the pane beside the sidebar in the
    /// sidebar's glass: at accessibility3 the opened item's form starts
    /// closest to it, and every column of the strip between the sidebar's
    /// rows and its edge is one color from the bar to the foot, light and
    /// dark, in either direction. Opt in as the tests above.
    func testAnIPadsSidebarShowsNothingOfThePaneBesideIt() throws {
        try optIn()
        let starter = IOSHost.runtimePackage.deletingLastPathComponent().appendingPathComponent("templates/app")
        let copy = try IOSHostTests.copy(of: starter)
        defer { try? FileManager.default.removeItem(at: IOSHostTests.scratch) }
        let scratch = IOSHostTests.scratch.appendingPathComponent("sim")
        let hosts = try SimulatorHosts { device in
            try Simulator.leased(device) { simulator in
                try IOSHost(package: copy, product: "TideStarterScenes", scratch: scratch.appendingPathComponent(device), simulator: simulator)
            }
        }
        defer { hosts.close() }
        for (locale, dark) in [("en", false), ("en", true), ("fa", false), ("fa", true)] {
            let iPad = Variant("ipad", platform: "iPad", width: 1032, height: 1376, dark: dark, textSize: "accessibility3", locale: locale)
            let path = scratch.appendingPathComponent("glass.png").path
            let shown = try Captures.capture(hosts, "detail", store: iPad, to: path).elements
            let sidebar = try XCTUnwrap(shown.first { $0.role == "sidebar" }, "\(shown)").frame
            let pixels = try Pixels(path)
            for inset in stride(from: 2.0, through: 7, by: 1) {
                let x = locale == "fa" ? sidebar[0] + inset : sidebar[0] + sidebar[2] - inset
                let column = pixels.within(x: x, y: 120, width: 0.5, height: 1200)
                func spread(_ channel: (Pixels.RGB) -> Double) -> Double { column.map(channel).max()! - column.map(channel).min()! }
                let most = max(spread(\.red), spread(\.green), spread(\.blue))
                XCTAssertLessThanOrEqual(most * 255, 3, "\(locale) dark \(dark): the pane is seen \(inset) pt inside the sidebar's edge")
            }
        }
    }

    /// An iPad sidebar's glass is the system's color, and so is iPhone Duo's
    /// unfolded, so what only shows it (the column, its list, a stock row)
    /// has no `background`; what the app fills, a row or the whole column,
    /// has the color it fills it with. Opt in as the tests above.
    func testOnlyWhatTheAppFillsInAnIPadSidebarHasABackground() throws {
        guard ProcessInfo.processInfo.environment["TIDE_SIMULATOR_TESTS"] == "1" else {
            throw XCTSkip("leases simulators: TIDE_SIMULATOR_TESTS=1 runs it")
        }
        guard !(ProcessInfo.processInfo.environment["PATH"] ?? "").contains("tide-host-standins") else {
            throw XCTSkip("HostTests stood in for xcrun: run it alone, TIDE_SIMULATOR_TESTS=1 swift test --filter SimulatorTests")
        }
        let starter = IOSHost.runtimePackage.deletingLastPathComponent().appendingPathComponent("templates/app")
        let copy = try IOSHostTests.copy(of: starter)
        defer { try? FileManager.default.removeItem(at: IOSHostTests.scratch) }
        let screens = copy.appendingPathComponent("Sources/TideStarterApp/Screens.swift")
        var text = try String(contentsOf: screens, encoding: .utf8)
        // One row filled, one filled translucent, and the column itself once
        // no item is in it.
        let filled = "Color(red: 0.8, green: 0.2, blue: 0.4)"
        for (old, new) in [
            (".tag(item.id)", ".tag(item.id).listRowBackground([\"item-second\": \(filled), \"item-third\": \(filled).opacity(0.2)][item.id])"),
            ("under its white text.\n        .tint(DesignTokens.Colors.accentFill)", "\n        .tint(DesignTokens.Colors.accentFill).scrollContentBackground(.hidden).background(items.isEmpty ? \(filled) : .clear)"),
        ] {
            XCTAssertTrue(text.contains(old), old)
            text = text.replacingOccurrences(of: old, with: new)
        }
        try text.write(to: screens, atomically: true, encoding: .utf8)
        let scratch = IOSHostTests.scratch.appendingPathComponent("sim")
        let hosts = try SimulatorHosts { device in
            try Simulator.leased(device) { simulator in
                try IOSHost(package: copy, product: "TideStarterScenes", scratch: scratch.appendingPathComponent(device), simulator: simulator)
            }
        }
        defer { hosts.close() }
        // iPhone Duo unfolded is an iPad at regular width: its sidebar is
        // the system's as well.
        for (platform, width, height, dark) in [("iPad", 1032.0, 1376.0, false), ("iPad", 1032, 1376, true), ("iPhone Duo", 951, 669, false), ("iPhone Duo", 951, 669, true)] {
            func elements(_ scenario: String) throws -> [Element] {
                let variant = Variant("v", platform: platform, width: width, height: height, dark: dark)
                return try Captures.capture(hosts, scenario, store: variant, to: scratch.appendingPathComponent("\(scenario).png").path).elements
            }
            let loaded = try elements("list-loaded")
            func row(_ id: String) throws -> String? { try Self.rowFill(id, in: loaded) }
            let column = try XCTUnwrap(loaded.first { $0.role == "sidebar" })
            let list = try XCTUnwrap(loaded.first { $0.role == "container" && $0.frame[2] == column.frame[2] })
            let said = "\(platform), \(dark ? "dark" : "light")"
            XCTAssertNil(column.background, said)
            XCTAssertNil(list.background, said)
            XCTAssertNil(try row("item-first"), "a stock row, \(said)")
            XCTAssertEqual(try row("item-second"), "#CC3366", said)
            XCTAssertNotNil(try row("item-third"), "translucent, \(said)")
            let empty = try XCTUnwrap(elements("list-empty").first { $0.role == "sidebar" })
            XCTAssertEqual(empty.background, "#CC3366", "the column, \(said)")
        }
    }

    /// In the inspector a short translation of Edit used to leave just
    /// 36 pt to tap at Large and 41 at accessibility3. Opt in as above.
    func testTheStartersEditHasRoomInAnIPadInspectorInPunjabi() throws {
        try optIn()
        defer { try? FileManager.default.removeItem(at: IOSHostTests.scratch) }
        let copy = try IOSHostTests.copyWithDetailInspector()
        let catalog = copy.appendingPathComponent("Sources/TideStarterApp/Localizable.xcstrings")
        var file = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: catalog)) as? [String: Any])
        var strings = try XCTUnwrap(file["strings"] as? [String: Any])
        strings["Edit"] = ["localizations": ["pa": ["stringUnit": ["state": "translated", "value": "ਸੋਧੋ"]]]]
        file["strings"] = strings
        try JSONSerialization.data(withJSONObject: file).write(to: catalog)
        let scratch = IOSHostTests.scratch.appendingPathComponent("sim")
        let hosts = try SimulatorHosts(targets: ["iPadOS"]) { device in
            try Simulator.leased(device) { simulator in
                try IOSHost(package: copy, product: "TideStarterScenes", scratch: scratch.appendingPathComponent(device), simulator: simulator)
            }
        }
        defer { hosts.close() }
        for textSize in ["large", "accessibility3"] {
            let iPad = Variant("ipad", platform: "iPad", width: 1032, height: 1376, textSize: textSize, locale: "pa")
            let shown = try Captures.capture(hosts, "detail", store: iPad, to: scratch.appendingPathComponent("detail.png").path).elements
            let edit = try XCTUnwrap(shown.first { $0.id == "detail.edit" })
            XCTAssertEqual(edit.label, "ਸੋਧੋ")
            let target = edit.hit ?? edit.frame
            XCTAssertGreaterThanOrEqual(min(target[2], target[3]), 44, "\(textSize): \(target)")
        }
    }

    /// An `.inspector` iOS presents as a sheet at compact width is drawn as
    /// a `.sheet` is: the iPhone's capture of the opened item shows it, its
    /// elements read where the sheet is drawn (a 2026-12-21 QA trial's plan
    /// showed the list alone, `detail.note` in no element). Opt in as above.
    func testAnInspectorPresentedAsASheetAtCompactWidthIsDrawnIntoAnIPhoneCapture() throws {
        try optIn()
        defer { try? FileManager.default.removeItem(at: IOSHostTests.scratch) }
        let copy = try IOSHostTests.copyWithDetailInspector()
        let scratch = IOSHostTests.scratch.appendingPathComponent("sim")
        let hosts = try SimulatorHosts(targets: ["iOS"]) { device in
            try Simulator.leased(device) { simulator in
                try IOSHost(package: copy, product: "TideStarterScenes", scratch: scratch.appendingPathComponent(device), simulator: simulator)
            }
        }
        defer { hosts.close() }
        let iPhone = Variant("iphone-6.3", platform: "iPhone", width: 393, height: 852, locale: "en")
        let captured = try Captures.capture(hosts, "detail", store: iPhone, to: scratch.appendingPathComponent("detail.png").path)
        let ids = captured.elements.map(\.id)
        XCTAssertTrue(ids.contains("detail.note"), "\(ids)")
        XCTAssertNil(Captures.failing(hosts.catalog, [captured])["detail"], "\(ids)")
        // One the state keeps closed stays closed.
        let screens = copy.appendingPathComponent("Sources/TideStarterApp/Screens.swift")
        let text = try String(contentsOf: screens, encoding: .utf8)
        try text.replacingOccurrences(of: ".inspector(isPresented: .constant(true))", with: ".inspector(isPresented: .constant(false))").write(to: screens, atomically: true, encoding: .utf8)
        XCTAssertNil(hosts.handle(HostCommand(.reload)).reload?.error)
        let closed = try Captures.capture(hosts, "detail", store: iPhone, to: scratch.appendingPathComponent("closed.png").path)
        XCTAssertEqual(closed.elements.map(\.id), ["container"])
    }

    /// An iPad's inspector is glass the system draws, and so are the
    /// sections of a stock grouped Form on it: neither has a `background`.
    /// What the app fills there, a row or the whole column, has the color it
    /// fills it with. A `.bordered` button that fills its row to the edges
    /// leaves it none, there and on the screen beside it. Opt in as the
    /// tests above.
    func testOnlyWhatTheAppFillsInAnIPadsInspectorHasABackground() throws {
        try optIn()
        let starter = IOSHost.runtimePackage.deletingLastPathComponent().appendingPathComponent("templates/app")
        let copy = try IOSHostTests.copy(of: starter)
        defer { try? FileManager.default.removeItem(at: IOSHostTests.scratch) }
        let screens = copy.appendingPathComponent("Sources/TideStarterApp/Screens.swift")
        let text = try String(contentsOf: screens, encoding: .utf8)
        let split = "NavigationSplitView(columnVisibility: $columns) { sidebar } detail: { pane }\n            .navigationSplitViewStyle(.balanced)"
        XCTAssertTrue(text.contains(split))
        // A row filled, one filled translucent, and the column itself once
        // no item is in it.
        let filled = "Color(red: 0.8, green: 0.2, blue: 0.4)"
        func whole(_ id: String) -> String {
            "Section { Button {} label: { Text(verbatim: \"Take Down\").frame(maxWidth: .infinity) }.buttonStyle(.bordered).controlSize(.large).tint(.primary).frame(maxWidth: .infinity).accessibilityIdentifier(\"\(id)\").listRowBackground(Color.clear).listRowInsets(EdgeInsets()) }"
        }
        func behind(_ id: String) -> String {
            "Section { Button {} label: { Text(verbatim: \"Stir\").frame(maxWidth: .infinity) }.buttonStyle(.bordered).controlSize(.large).tint(.primary).accessibilityIdentifier(\"\(id)\").listRowBackground(Rectangle().fill(\(filled))) }"
        }
        try text.replacingOccurrences(of: split, with: """
        NavigationStack {
                        Form {
                            \(whole("pane-whole"))
                            \(behind("pane-behind"))
                        }
                        .formStyle(.grouped)
                        .navigationTitle(Text(verbatim: "Tasks"))
                    }
                    .inspector(isPresented: .constant(true)) {
                        NavigationStack {
                            Form {
                                Section { Text(verbatim: "Soup").accessibilityIdentifier("stock") } footer: { Text(verbatim: "Hot") }
                                Section { Text(verbatim: "Bread").accessibilityIdentifier("filled").listRowBackground(\(filled)) }
                                Section { Text(verbatim: "Salt").accessibilityIdentifier("tinted").listRowBackground(\(filled).opacity(0.2)) }
                                Section { Button {} label: { Text(verbatim: "Skim").frame(maxWidth: .infinity) }.buttonStyle(.bordered).controlSize(.large).tint(.primary).accessibilityIdentifier("bordered").listRowBackground(Color.clear) }
                                \(behind("behind"))
                                \(whole("whole"))
                                Section { Text(verbatim: "Rye").frame(maxWidth: .infinity, minHeight: 52).accessibilityIdentifier("composited").background(Rectangle().fill(\(filled)).compositingGroup()).listRowInsets(EdgeInsets()) }
                            }
                            .formStyle(.grouped)
                            .scrollContentBackground(state.items.isEmpty ? .hidden : .automatic)
                            .background(state.items.isEmpty ? \(filled) : .clear)
                            .navigationTitle(Text(verbatim: "Day"))
                            .navigationBarTitleDisplayMode(.inline)
                        }
                        .inspectorColumnWidth(330)
                    }
        """).write(to: screens, atomically: true, encoding: .utf8)
        let scratch = IOSHostTests.scratch.appendingPathComponent("sim")
        let hosts = try SimulatorHosts { device in
            try Simulator.leased(device) { simulator in
                try IOSHost(package: copy, product: "TideStarterScenes", scratch: scratch.appendingPathComponent(device), simulator: simulator)
            }
        }
        defer { hosts.close() }
        for (dark, locale) in [(false, "en"), (true, "en"), (false, "fa")] {
            let said = "\(locale), dark \(dark)"
            func elements(_ scenario: String) throws -> [Element] {
                let iPad = Variant("ipad", platform: "iPad", width: 1032, height: 1376, dark: dark, locale: locale)
                return try Captures.capture(hosts, scenario, store: iPad, to: scratch.appendingPathComponent("\(scenario).png").path).elements
            }
            func column(_ elements: [Element]) throws -> Element {
                try XCTUnwrap(elements.first { $0.role == "container" && $0.frame == [locale == "fa" ? 0 : 702, 0, 330, 1376] }, "\(said): \(elements)")
            }
            let loaded = try elements("list-loaded")
            XCTAssertNil(try column(loaded).background, said)
            XCTAssertNil(try Self.rowFill("stock", in: loaded), "a stock section, \(said)")
            XCTAssertEqual(try Self.rowFill("filled", in: loaded), "#CC3366", said)
            XCTAssertNotNil(try Self.rowFill("tinted", in: loaded), "translucent, \(said)")
            XCTAssertNil(try Self.rowFill("bordered", in: loaded), "a stock button's own fill, \(said)")
            XCTAssertEqual(try Self.rowFill("behind", in: loaded), "#CC3366", "a fill behind a stock button, \(said)")
            XCTAssertNil(try Self.rowFill("whole", in: loaded), "a stock button filling its row, \(said)")
            XCTAssertEqual(try Self.rowFill("composited", in: loaded), "#CC3366", "a composited fill of the app's, \(said)")
            XCTAssertNil(try Self.rowFill("pane-whole", in: loaded), "a stock button filling its row on a screen, \(said)")
            XCTAssertEqual(try Self.rowFill("pane-behind", in: loaded), "#CC3366", "a fill behind a stock button on a screen, \(said)")
            XCTAssertEqual(try column(elements("list-empty")).background, "#CC3366", "the column, \(said)")
        }
    }

    /// A stock grouped Form's header as tall as its inspector is on the
    /// system's glass and has no `background`, though UIKit keeps the row
    /// under it, past the window's foot, hidden where the header is drawn (a
    /// QA trial of 0.1.195, `#D4E1E1` on iPhone Duo at accessibility3); one
    /// the app fills to its sides has its fill's. Opt in as the tests above.
    func testAHeaderFillingAnInspectorHasABackgroundOnlyWhereTheAppFillsIt() throws {
        try optIn()
        let copy = try IOSHostTests.copyWithDetailInspector()
        defer { try? FileManager.default.removeItem(at: IOSHostTests.scratch) }
        let screens = copy.appendingPathComponent("Sources/TideStarterApp/Screens.swift")
        let text = try String(contentsOf: screens, encoding: .utf8)
        let pane = "NavigationStack { pane }"
        XCTAssertTrue(text.contains(pane))
        try text.replacingOccurrences(of: pane, with: """
        NavigationStack {
                                Form {
                                    Section { Color.green.frame(height: 400).listRowInsets(EdgeInsets()) } header: {
                                        Text(verbatim: "When I sit down it rides up on the left and stays there, and when I stand up again I have to pull it straight before anybody sees, so I think the left side is cut shorter.").font(.title3.weight(.semibold)).foregroundStyle(.black).textCase(nil)
                                            .fixedSize(horizontal: false, vertical: true).accessibilityIdentifier("words")
                                            .background((state.items.isEmpty ? Color(red: 0.8, green: 0.2, blue: 0.4) : .clear).padding(.horizontal, -40))
                                    }
                                }
                                .formStyle(.grouped)
                            }
        """).write(to: screens, atomically: true, encoding: .utf8)
        let scratch = IOSHostTests.scratch.appendingPathComponent("sim")
        let hosts = try leased(copy, scratch, product: "TideStarterScenes")
        defer { hosts.close() }
        for dark in [false, true] {
            for (scenario, fill) in [("list-loaded", nil), ("list-empty", "#CC3366")] {
                let duo = Variant("duo", platform: "iPhone Duo", width: 951, height: 669, dark: dark, textSize: "accessibility3")
                let elements = try Captures.capture(hosts, scenario, store: duo, to: scratch.appendingPathComponent("\(scenario).png").path).elements
                XCTAssertEqual(try Self.rowFill("words", in: elements), fill, "\(scenario), dark \(dark): \(elements)")
            }
        }
    }

    /// A grouped Form low in an iPad's pane, under a button's white `Canvas`
    /// on the same background, runs under the sidebar, which at
    /// accessibility3 covers more of it than its rows leave in the pane: its
    /// fill is the one the pane shows beside the sidebar, and where the app
    /// gives it another, that one; the pane's is not the picture's. Opt in
    /// as the tests above.
    func testAFormLowInAnIPadsPaneHasTheColorShownBesideTheSidebar() throws {
        try optIn()
        let starter = IOSHost.runtimePackage.deletingLastPathComponent().appendingPathComponent("templates/app")
        let copy = try IOSHostTests.copy(of: starter)
        defer { try? FileManager.default.removeItem(at: IOSHostTests.scratch) }
        let screens = copy.appendingPathComponent("Sources/TideStarterApp/Screens.swift")
        let text = try String(contentsOf: screens, encoding: .utf8)
        let pane = "{ sidebar } detail: { pane }\n            .navigationSplitViewStyle"
        XCTAssertTrue(text.contains(pane))
        try text.replacingOccurrences(of: pane, with: """
        { sidebar } detail: {
                    VStack(spacing: 0) {
                        Button {} label: {
                                    Canvas { context, size in
                                        context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(.white))
                                    }
                                }
                                .buttonStyle(.plain).frame(width: 560, height: 600).accessibilityLabel(Text(verbatim: "Quilt"))
                        Form { ForEach(0..<12, id: \\.self) { Text(verbatim: "Piece \\($0)") } }
                            .scrollContentBackground(state.items.isEmpty ? .hidden : .automatic)
                            .background(Color(red: 0.8, green: 0.2, blue: 0.4))
                    }
                    .frame(maxWidth: .infinity)
                    .background(Color(uiColor: .systemGroupedBackground))
                }
                    .navigationSplitViewStyle
        """).write(to: screens, atomically: true, encoding: .utf8)
        let scratch = IOSHostTests.scratch.appendingPathComponent("sim")
        let hosts = try SimulatorHosts { device in
            try Simulator.leased(device) { simulator in
                try IOSHost(package: copy, product: "TideStarterScenes", scratch: scratch.appendingPathComponent(device), simulator: simulator)
            }
        }
        defer { hosts.close() }
        for (scenario, fill) in [("list-loaded", "#F2F2F7"), ("list-empty", "#CC3366")] {
            let iPad = Variant("ipad", platform: "iPad", width: 1032, height: 1376, textSize: "accessibility3")
            let elements = try Captures.capture(hosts, scenario, store: iPad, to: scratch.appendingPathComponent("\(scenario).png").path).elements
            let column = try XCTUnwrap(elements.first { $0.role == "sidebar" }, "\(elements)")
            let planes = elements.filter { $0.role == "container" && $0.frame[0] == 0 && $0.frame[2] == 1032 }
            let form = try XCTUnwrap(planes.first { $0.frame[1] > 0 }, "\(elements)")
            XCTAssertEqual([column.frame[0], column.frame[2]], [0, 420], "over the Form's left")
            XCTAssertEqual(form.background, fill, scenario)
            XCTAssertEqual(planes.first { $0.frame[1] == 0 }?.background, "#F2F2F7", "the pane, \(scenario)")
        }
    }

    /// A `Canvas` named for VoiceOver with `.accessibilityLabel` and no
    /// trait heading a grouped Form's section, which iOS reads as static
    /// text there, is captured as an `image`: no text, no color of words,
    /// so `contrast` judges none of its drawing (Bryggja's boat, read
    /// #000000 on #1F4F78 at 2.44:1, a QA trial of 0.1.152). Opt in as the
    /// tests above.
    func testALabelledCanvasIsCapturedAsAnImage() throws {
        try optIn()
        let starter = IOSHost.runtimePackage.deletingLastPathComponent().appendingPathComponent("templates/app")
        let copy = try IOSHostTests.copy(of: starter)
        defer { try? FileManager.default.removeItem(at: IOSHostTests.scratch) }
        let screens = copy.appendingPathComponent("Sources/TideStarterApp/Screens.swift")
        let text = try String(contentsOf: screens, encoding: .utf8)
        let pane = "{ sidebar } detail: { pane }\n            .navigationSplitViewStyle"
        XCTAssertTrue(text.contains(pane))
        try text.replacingOccurrences(of: pane, with: """
        { sidebar } detail: {
                    Form {
                        Section {
                            Text(verbatim: "Hull")
                        } header: {
                            Canvas { context, size in
                                context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(Color(red: 0.12, green: 0.31, blue: 0.47)))
                                context.fill(Path(ellipseIn: CGRect(x: 20, y: 30, width: size.width - 40, height: 50)), with: .color(.black))
                            }
                            .frame(height: 110)
                            .accessibilityLabel(Text(verbatim: "A boat"))
                        }
                    }
                    .formStyle(.grouped)
                }
                    .navigationSplitViewStyle
        """).write(to: screens, atomically: true, encoding: .utf8)
        let scratch = IOSHostTests.scratch.appendingPathComponent("sim")
        let hosts = try SimulatorHosts { device in
            try Simulator.leased(device) { simulator in
                try IOSHost(package: copy, product: "TideStarterScenes", scratch: scratch.appendingPathComponent(device), simulator: simulator)
            }
        }
        defer { hosts.close() }
        let iPad = Variant("ipad", platform: "iPad", width: 1032, height: 1376, dark: true)
        let elements = try Captures.capture(hosts, "list-loaded", store: iPad, to: scratch.appendingPathComponent("list-loaded.png").path).elements
        let boat = try XCTUnwrap(elements.first { $0.label == "A boat" }, "\(elements)")
        XCTAssertEqual(boat.role, "image", "\(boat)")
        XCTAssertNil(boat.text, "\(boat)")
        XCTAssertNil(boat.foreground, "\(boat)")
    }

    /// The starter's opened iPad row keeps the accent of a list with focus
    /// in a right-to-left session drawn after a left-to-right one, as in
    /// every one left to right, and in a session captured after another
    /// opened. Opt in as the tests above.
    func testARightToLeftIPadsSelectedRowIsFilledAsALeftToRightOnes() throws {
        try optIn()
        let starter = IOSHost.runtimePackage.deletingLastPathComponent().appendingPathComponent("templates/app")
        let copy = try IOSHostTests.copy(of: starter)
        defer { try? FileManager.default.removeItem(at: IOSHostTests.scratch) }
        let scratch = IOSHostTests.scratch.appendingPathComponent("sim")
        let hosts = try SimulatorHosts { device in
            try Simulator.leased(device) { simulator in
                try IOSHost(package: copy, product: "TideStarterScenes", scratch: scratch.appendingPathComponent(device), simulator: simulator)
            }
        }
        defer { hosts.close() }
        func fill(_ elements: [Element]) throws -> String? { try Self.rowFill("item-first", in: elements) }
        for textSize in ["large", "accessibility3"] {
            for dark in [false, true] {
                for locale in ["en", "fa"] {
                    let variant = Variant("ipad-\(locale)-\(textSize)-\(dark)", platform: "iPad", width: 1032, height: 1376, dark: dark, textSize: textSize, locale: locale)
                    let elements = try Captures.capture(hosts, "detail", store: variant, to: scratch.appendingPathComponent("\(variant.id).png").path).elements
                    XCTAssertEqual(try fill(elements), "#0A5FCC", variant.id)
                }
            }
        }
        for locale in ["en", "fa"] {
            var open = HostCommand(.open, session: locale, scenario: "detail", finished: true)
            open.store = Variant("ipad-\(locale)", platform: "iPad", width: 1032, height: 1376, locale: locale)
            XCTAssertNil(hosts.handle(open).error)
        }
        for locale in ["en", "fa", "en"] {
            let path = scratch.appendingPathComponent("open-\(locale).png").path
            let capture = try XCTUnwrap(hosts.handle(HostCommand(.capture, session: locale, path: path)).capture)
            XCTAssertEqual(try fill(capture.elements), "#0A5FCC", "\(locale), both open")
        }
    }

    /// A field is drawn as in an app launched in the variant's language,
    /// measured in a probe launched with `-AppleLanguages (ar)` (iOS 27.2):
    /// the prompt of an empty one starts at the right in Arabic, and typed
    /// text at the side its own letters start from, in either language. An
    /// English session beside the Arabic one is drawn as before it opened.
    /// Opt in as the tests above.
    func testAnArabicFieldsPromptStartsAtTheRightAndItsTextByItsLetters() throws {
        try optIn()
        let scratch = FileManager.default.temporaryDirectory.appendingPathComponent("tide-sim-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: scratch) }
        let hosts = try leased(HostTests.package, scratch)
        defer { hosts.close() }
        func run(_ command: HostCommand) throws -> HostReply {
            let reply = hosts.handle(command)
            XCTAssertNil(reply.error, "\(command.command)")
            return reply
        }
        func open(_ locale: String) throws {
            var command = HostCommand(.open, session: locale, scenario: "list-loaded", finished: true)
            command.store = Variant("iphone-\(locale)", platform: "iPhone", width: 393, height: 852, locale: locale)
            _ = try run(command)
        }
        /// The frame, and whether the field's first 60 points and
        /// its last 60 hold ink, inside its border.
        func drawn(_ session: String) throws -> (pixels: Pixels, ink: [Bool]) {
            let path = scratch.appendingPathComponent("\(session).png").path
            let capture = try XCTUnwrap(try run(HostCommand(.capture, session: session, path: path)).capture)
            let frame = try XCTUnwrap(capture.elements.first { $0.id == "tasks.draft" }, "\(capture.elements)").frame
            let pixels = try Pixels(path)
            return (pixels, [frame[0] + 4, frame[0] + frame[2] - 64].map { x in
                pixels.within(x: x, y: frame[1] + 8, width: 60, height: frame[3] - 16).contains { max($0.red, $0.green, $0.blue) < 0.85 }
            })
        }
        let (left, right) = ([true, false], [false, true])
        try open("en")
        let english = try drawn("en")
        XCTAssertEqual(english.ink, left, "English prompt")
        try open("ar")
        XCTAssertEqual(try drawn("ar").ink, right, "Arabic prompt")
        XCTAssertTrue(try drawn("en").pixels.same(as: english.pixels), "English with an Arabic session open")
        for session in ["ar", "en"] {
            for (text, side) in [("Soup", left), ("شوربة", right)] {
                _ = try run(HostCommand(.clear, session: session, target: "tasks.draft"))
                _ = try run(HostCommand(.type, session: session, target: "tasks.draft", text: text))
                XCTAssertEqual(try drawn(session).ink, side, "\(session) \(text)")
            }
            _ = try run(HostCommand(.clear, session: session, target: "tasks.draft"))
        }
        // Emptied again, in turn: each prompt back at its own side.
        XCTAssertEqual(try drawn("ar").ink, right, "Arabic prompt, emptied")
        XCTAssertEqual(try drawn("en").ink, left, "English prompt, emptied")
        // The caret, at the side the prompt starts from, is none of its color.
        for session in ["ar", "en"] {
            func color(_ focused: String?) throws -> String? {
                _ = try run(HostCommand(.focus, session: session, target: focused))
                let path = scratch.appendingPathComponent("\(session)-\(focused ?? "none").png").path
                let field = try XCTUnwrap(try run(HostCommand(.capture, session: session, path: path)).capture).elements.first { $0.id == "tasks.draft" }
                XCTAssertNotNil(field?.prompt, session)
                return field?.foreground
            }
            let prompt = try XCTUnwrap(try color(nil), session)
            // It blinks: several frames, so some draw it.
            for _ in 0..<8 { XCTAssertEqual(try color("tasks.draft"), prompt, session) }
        }
    }

    /// An opened task's back button is the one an app Xcode builds draws,
    /// measured in a probe linked with the SDK and launched in English and
    /// in Hebrew (iOS 27.2): a 44 pt circle of glass, 16 pt from the edge it
    /// leads from, holding a chevron that points at that edge and no label.
    /// Opt in as the tests above.
    func testAnOpenedTasksBackButtonIsACircleOfGlassInEitherDirection() throws {
        try optIn()
        let scratch = FileManager.default.temporaryDirectory.appendingPathComponent("tide-sim-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: scratch) }
        let hosts = try leased(HostTests.package, scratch)
        defer { hosts.close() }
        try IOSHostSetupTests.assertRecordsItsSDK(IOSHost.builders(HostTests.package, "TasksScenes", [], forSimulator: true).1.executable().0, "iphonesimulator")
        for textSize in ["large", "accessibility3"] {
            for dark in [false, true] {
                /// The rows that hold the chevron's ink at each point column
                /// from the edge the bar leads from, outermost first.
                func chevron(_ locale: String) throws -> [(column: Int, rows: [Int])] {
                    let arabic = locale == "ar"
                    let variant = Variant("iphone-\(locale)-\(textSize)-\(dark)", platform: "iPhone", width: 393, height: 852, dark: dark, textSize: textSize, locale: locale)
                    let path = scratch.appendingPathComponent("\(variant.id).png").path
                    let elements = try Captures.capture(hosts, "detail", store: variant, to: path).elements
                    let back = try XCTUnwrap(elements.first { $0.role == "back" }, "\(elements)").frame
                    XCTAssertEqual([back[0], back[2], back[3]], [arabic ? 333 : 16, 44, 44], variant.id)
                    let pixels = try Pixels(path)
                    /// How far the point is from the bar's own color.
                    func ink(_ column: Int, _ row: Int) throws -> Double {
                        func at(_ column: Int) throws -> Pixels.RGB {
                            try XCTUnwrap(pixels.within(x: Double(arabic ? 392 - column : column), y: back[1] + Double(row), width: 1, height: 1).first)
                        }
                        let (drawn, bar) = (try at(column), try at(1))
                        return max(abs(drawn.red - bar.red), abs(drawn.green - bar.green), abs(drawn.blue - bar.blue))
                    }
                    // The glass: its rim crosses the circle's middle row.
                    XCTAssertGreaterThan(try (14..<19).map { try ink($0, 22) }.max() ?? 0, 0.02, variant.id)
                    return try (0..<80).map { column in (column, try (0..<44).filter { try ink(column, $0) > 0.5 }) }.filter { !$0.rows.isEmpty }
                }
                let english = try chevron("en"), arabic = try chevron("ar")
                for (locale, drawn) in [("en", english), ("ar", arabic)] {
                    let said = "\(locale) \(textSize) dark \(dark): \(drawn)"
                    let tip = try XCTUnwrap(drawn.first, said), end = try XCTUnwrap(drawn.last, said)
                    XCTAssertTrue(tip.column > 20 && end.column < 56, "inside the circle, no label: \(said)")
                    XCTAssertLessThan(tip.rows.last! - tip.rows[0], end.rows.last! - end.rows[0], "its tip outermost: \(said)")
                }
            }
        }
    }

    /// A bar under a list, the starter's Undo, sits above the home indicator,
    /// as on the device: 34 pt on an iPhone's 874 pt screen, and an iPad's 20.
    /// Opt in as the tests above.
    func testABarUnderAListIsDrawnWithinTheSafeArea() throws {
        try optIn()
        let starter = IOSHost.runtimePackage.deletingLastPathComponent().appendingPathComponent("templates/app")
        let copy = try IOSHostTests.copy(of: starter)
        defer { try? FileManager.default.removeItem(at: IOSHostTests.scratch) }
        let scratch = IOSHostTests.scratch.appendingPathComponent("sim")
        let hosts = try SimulatorHosts { device in
            try Simulator.leased(device) { simulator in
                try IOSHost(package: copy, product: "TideStarterScenes", scratch: scratch.appendingPathComponent(device), simulator: simulator)
            }
        }
        defer { hosts.close() }
        for (platform, width, height, safe) in [("iPhone", 393.0, 852.0, 840.0), ("iPad", 1032, 1376, 1356)] {
            let variant = Variant("bar-\(platform)", platform: platform, width: width, height: height)
            let shown = try Captures.capture(hosts, "delete-item", store: variant, to: scratch.appendingPathComponent("bar.png").path).elements
            let undo = try XCTUnwrap(shown.first { $0.id == "items.undo" }, "\(shown)").frame
            XCTAssertLessThanOrEqual(undo[1] + undo[3], safe, platform)
        }
        // In the iPad's sidebar it stands under the list: nothing of a row is
        // drawn behind or below it, at either size.
        for textSize in ["large", "accessibility3"] {
            let variant = Variant("beside-\(textSize)", platform: "iPad", width: 1032, height: 1376, textSize: textSize)
            let path = scratch.appendingPathComponent("\(variant.id).png").path
            let shown = try Captures.capture(hosts, "delete-item", store: variant, to: path).elements
            func frame(_ id: String) throws -> [Double] { try XCTUnwrap(shown.first { $0.id == id }, "\(variant.id): \(shown)").frame }
            let (words, undo, column) = (try frame("items.deleted"), try frame("items.undo"), try frame("sidebar"))
            let foot = max(words[1] + words[3], undo[1] + undo[3]) + 8 + 2
            let below = try Pixels(path).within(x: 20, y: foot, width: column[2] - 40, height: 1376 - foot)
            let ground = try XCTUnwrap(below.first)
            XCTAssertTrue(below.allSatisfy { abs($0.red - ground.red) < 0.03 && abs($0.blue - ground.blue) < 0.03 }, "\(variant.id): a row shows below the bar")
            let list = try XCTUnwrap(shown.filter { $0.role == "container" && $0.frame[2] == column[2] }.map { $0.frame[1] + $0.frame[3] }.max(), "\(shown)")
            XCTAssertLessThanOrEqual(list, min(words[1], undo[1]), "\(variant.id): the list ends above the bar")
        }
        // Over the iPhone's rows, which run past the screen and are the bar's
        // own color, it stands on ground of its own inside an edge.
        for textSize in ["large", "accessibility3"] {
            for dark in [false, true] {
                let variant = Variant("bar-\(textSize)-\(dark)", platform: "iPhone", width: 393, height: 852, dark: dark, textSize: textSize)
                let path = scratch.appendingPathComponent("\(variant.id).png").path
                let shown = try Captures.capture(hosts, "delete-item", store: variant, to: path).elements
                let words = try XCTUnwrap(shown.first { $0.id == "items.deleted" }, "\(shown)").frame
                let pixels = try Pixels(path)
                func apart(_ a: Pixels.RGB, _ b: Pixels.RGB) -> Double { max(abs(a.red - b.red), abs(a.green - b.green), abs(a.blue - b.blue)) }
                func across(_ y: Double) -> [Pixels.RGB] { pixels.within(x: 40, y: y, width: 313, height: 0.5) }
                let bar = try XCTUnwrap(pixels.within(x: words[0] - 4, y: words[1] + words[3] / 2, width: 0.5, height: 0.5).first)
                let edge = try XCTUnwrap(stride(from: words[1], to: words[1] - 40, by: -0.5).first { y in across(y).allSatisfy { apart($0, bar) > 0.04 } }, "\(variant.id): no edge")
                // The rows end above it, past the edge's blur: one color, not theirs.
                let ground = (4..<14).flatMap { across(edge - Double($0) / 2) }
                XCTAssertTrue(ground.allSatisfy { apart($0, ground[0]) < 0.02 }, "\(variant.id): a row reaches the bar")
                XCTAssertGreaterThan(apart(ground[0], bar), 0.02, "\(variant.id): the ground is the rows' color")
                XCTAssertGreaterThan(apart(across(edge)[0], ground[0]), 0.04, "\(variant.id): the edge is the ground's color")
            }
        }
    }

    /// The starter's loading spinner is a grey, as the words under it: the
    /// accent is on what can be pressed alone (design/plan.md), and an iOS
    /// spinner takes the tint around it. Opt in as the tests above.
    func testTheStartersSpinnerIsDrawnInGreyNotTheAccent() throws {
        try optIn()
        let starter = IOSHost.runtimePackage.deletingLastPathComponent().appendingPathComponent("templates/app")
        let copy = try IOSHostTests.copy(of: starter)
        defer { try? FileManager.default.removeItem(at: IOSHostTests.scratch) }
        let scratch = IOSHostTests.scratch.appendingPathComponent("sim")
        let hosts = try SimulatorHosts { device in
            try Simulator.leased(device) { simulator in
                try IOSHost(package: copy, product: "TideStarterScenes", scratch: scratch.appendingPathComponent(device), simulator: simulator)
            }
        }
        defer { hosts.close() }
        for (platform, width, height) in [("iPhone", 402.0, 874.0), ("iPad", 1032, 1376)] {
            for dark in [false, true] {
                let variant = Variant("spinner-\(platform)-\(dark)", platform: platform, width: width, height: height, dark: dark)
                let path = scratch.appendingPathComponent("\(variant.id).png").path
                let shown = try Captures.capture(hosts, "list-loading", store: variant, to: path).elements
                let wait = try XCTUnwrap(shown.first { $0.role == "progress" }, "\(shown)").frame
                // The indicator, 20 pt tall, is at the top, over its words.
                let drawn = try Pixels(path).within(x: wait[0], y: wait[1], width: wait[2], height: 20)
                let ground = try XCTUnwrap(drawn.first)
                XCTAssertGreaterThan(drawn.map { abs($0.red - ground.red) }.max()!, 0.1, "\(variant.id): no spinner in \(wait)")
                XCTAssertLessThan(drawn.map { $0.blue - $0.red }.max()!, 0.04, "\(variant.id): the accent's blue")
            }
        }
    }

    /// The starter's bars take the page's name once its heading has scrolled
    /// out, and say none before: the opened item's and the editor's sheet,
    /// each at rest and scrolled to its end, on an iPhone and on both of an
    /// iPhone Duo's displays; and scrolled by hand, down to its end and back. A longer
    /// sheet's name is whole in its heading at accessibility3. Opt in as the
    /// tests above.
    func testTheStartersBarsTakeTheNameOnceItsHeadingHasScrolledOut() throws {
        try optIn()
        let starter = IOSHost.runtimePackage.deletingLastPathComponent().appendingPathComponent("templates/app")
        let copy = try IOSHostTests.copy(of: starter)
        defer { try? FileManager.default.removeItem(at: IOSHostTests.scratch) }
        let model = copy.appendingPathComponent("Sources/TideStarterApp/Model.swift")
        let text = try String(contentsOf: model, encoding: .utf8), newItem = "LocalizedStringResource(\"New Item\""
        XCTAssertTrue(text.contains(newItem))
        try text.replacingOccurrences(of: newItem, with: "LocalizedStringResource(\"New Pysanka for Grandmother\"").write(to: model, atomically: true, encoding: .utf8)
        let scratch = IOSHostTests.scratch.appendingPathComponent("sim")
        let hosts = try SimulatorHosts { device in
            try Simulator.leased(device) { simulator in
                try IOSHost(package: copy, product: "TideStarterScenes", scratch: scratch.appendingPathComponent(device), simulator: simulator)
            }
        }
        defer { hosts.close() }
        /// Where `elements` show `name` as the page's or the bar's, not as
        /// the sidebar's row of an unfolded iPhone Duo; nor a heading the
        /// host still lists above the bar, scrolled off the window's top.
        func saying(_ name: String, _ elements: [Element]) -> [String] {
            let bar = elements.filter { $0.id == "navigation-bar" }.map { $0.frame[1] }.min() ?? 0
            return elements.filter { $0.role == "text" && $0.text == name && $0.frame[1] + $0.frame[3] > bar }.map(\.id)
        }
        for (display, width, height) in [("iPhone", 402.0, 874.0), ("iPhone Duo", 466, 678), ("iPhone Duo", 951, 669)] {
            for textSize in ["large", "accessibility3"] {
                let variant = Variant("bar-\(Int(width))-\(textSize)", platform: display, width: width, height: height, textSize: textSize)
                let said = variant.id
                func drawn(_ scenario: String) throws -> [Element] {
                    let capture = try Captures.capture(hosts, scenario, store: variant, to: scratch.appendingPathComponent("\(scenario).png").path)
                    if scenario.hasSuffix("-end") {
                        // No more is left than the Form's own margin under its last box.
                        XCTAssertLessThan(try XCTUnwrap(capture.beyond, "\(scenario) \(said)").below, 60, "\(scenario) \(said)")
                    }
                    return capture.elements
                }
                XCTAssertEqual(try saying("Book the dentist for next week", drawn("detail")), ["detail.title"], said)
                let editor = try drawn("new-item")
                XCTAssertEqual(saying("New Pysanka for Grandmother", editor), ["editor.title"], said)
                XCTAssertEqual(editor.filter(\.misfits).map(\.id), [], said)
                XCTAssertEqual(try saying("Pack for Lisbon", drawn("detail-end")), ["navigation-title"], said)
                XCTAssertEqual(try saying("Edit Item", drawn("edit-item-end")), ["navigation-title"], said)
            }
        }
        let phone = Variant("hand", platform: "iPhone", width: 402, height: 874)
        var open = HostCommand(.open, session: "hand", scenario: "detail-end", finished: true)
        open.store = phone
        XCTAssertNil(hosts.handle(open).error)
        defer { _ = hosts.handle(HostCommand(.close, session: "hand")) }
        // Up to its top, a little down, the heading half under the bar, and past it.
        for (dy, says) in [(-3000.0, ["detail.title"]), (22, ["detail.title"]), (3000, ["navigation-title"]), (-3000, ["detail.title"])] {
            var wheel = HostCommand(.wheel, session: "hand")
            (wheel.x, wheel.y, wheel.dx, wheel.dy) = (200, 500, 0, dy)
            XCTAssertNil(hosts.handle(wheel).error)
            let shown = try XCTUnwrap(hosts.handle(HostCommand(.capture, session: "hand", path: scratch.appendingPathComponent("hand.png").path)).capture).elements
            XCTAssertEqual(saying("Pack for Lisbon", shown), says, "wheeled \(dy): \(shown)")
        }
    }

    /// Scrolled in an inspector, whose glass the system draws, the bar over
    /// the starter's opened item is that glass: no word of the note is read
    /// behind it and it is no band of its own, on an iPad and an unfolded
    /// iPhone Duo, light and dark. The line that says where it is, is the
    /// one `tide-xcode help layout` has the app write. Opt in as the tests
    /// above.
    func testAScrolledBarInAnInspectorIsTheInspectorsGlass() throws {
        try optIn()
        defer { try? FileManager.default.removeItem(at: IOSHostTests.scratch) }
        let help = try String(contentsOf: IOSHost.runtimePackage.deletingLastPathComponent().appendingPathComponent("cmd/main/main.mbt"), encoding: .utf8)
        let starters = ".named(Text(verbatim: item.title), once: $heading", helps = "\(starters), onGlass: closes)"
        XCTAssertTrue(help.contains(helps), helps)
        let copy = try IOSHostTests.copyWithDetailInspector()
        let screens = copy.appendingPathComponent("Sources/TideStarterApp/Screens.swift")
        let text = try String(contentsOf: screens, encoding: .utf8)
        XCTAssertTrue(text.contains("\(starters))"))
        try text.replacingOccurrences(of: "\(starters))", with: helps.replacingOccurrences(of: "closes", with: "true"))
            .write(to: screens, atomically: true, encoding: .utf8)
        let hosts = try leased(copy, IOSHostTests.scratch.appendingPathComponent("sim"), product: "TideStarterScenes")
        defer { hosts.close() }
        for (display, width, height) in [("iPad", 1032.0, 1376.0), ("iPhone Duo", 951, 669)] {
            for dark in [false, true] {
                let said = "\(display), dark \(dark)"
                let variant = Variant("glass-\(Int(width))-\(dark)", platform: display, width: width, height: height, dark: dark, textSize: "accessibility3")
                let path = IOSHostTests.scratch.appendingPathComponent("glass.png").path
                let shown = try Captures.capture(hosts, "detail-end", store: variant, to: path).elements
                XCTAssertTrue(shown.contains { $0.id == "navigation-title" && $0.text == "Pack for Lisbon" }, said)
                let bar = try XCTUnwrap(shown.first { $0.id == "navigation-bar" && $0.frame[0] > 0 }, "\(said): \(shown)").frame
                // The column's glass beside the note's box, under the bar;
                // and all the bar shows over its buttons.
                let pixels = try Pixels(path), left = bar[0]
                let glass = try XCTUnwrap(pixels.within(x: left + 6, y: bar[1] + bar[3] + 60, width: 1, height: 1).first)
                let over = pixels.within(x: left + 10, y: 2, width: 340, height: 14)
                let off = over.map { max(abs($0.red - glass.red), abs($0.green - glass.green), abs($0.blue - glass.blue)) }.max()
                XCTAssertLessThanOrEqual(try XCTUnwrap(off), 8.0 / 255, "\(said): the bar against \(glass)")
            }
        }
    }

    /// A date is in the calendar of the variant's locale, as on an iPhone set
    /// to it: a `Text` the app formats and a compact `DatePicker`, whichever
    /// locale was drawn before. A calendar the app sets itself stays. Opt in
    /// as the tests above.
    func testDatesAreInTheVariantsCalendar() throws {
        try optIn()
        let copy = try IOSHostTests.copyOfTasks()
        defer { try? FileManager.default.removeItem(at: IOSHostTests.scratch) }
        let screens = copy.appendingPathComponent("Sources/TasksApp/Screens.swift")
        let text = try String(contentsOf: screens, encoding: .utf8)
        let title = "            Text(item.title).font(.title2).accessibilityAddTraits(.isHeader).semantic(TasksID.detailTitle)\n"
        XCTAssertTrue(text.contains(title))
        let day = "Date(timeIntervalSince1970: 1_796_774_400)" // 2026-12-09
        func dates(_ id: String) -> String {
            """
                        Text(\(day), format: .dateTime.day().month().year()).accessibilityIdentifier("\(id).text")
                        DatePicker(selection: .constant(\(day)), displayedComponents: .date) { Text(verbatim: "x") }.accessibilityIdentifier("\(id).picker")

            """
        }
        try text.replacingOccurrences(of: title, with: dates("variant") + "            Group {\n" + dates("own") + "            }.environment(\\.calendar, Calendar(identifier: .hebrew))\n")
            .write(to: screens, atomically: true, encoding: .utf8)
        let hosts = try leased(copy, IOSHostTests.scratch)
        defer { hosts.close() }
        for (locale, year, hebrew) in [("en", "2026", "5787"), ("th", "2569", "5787"), ("fa", "۱۴۰۵", "۵۷۸۷"), ("en", "2026", "5787")] {
            let path = IOSHostTests.scratch.appendingPathComponent("\(locale).png").path
            let elements = try Captures.capture(hosts, "detail", store: Variant("iphone-\(locale)", platform: "iPhone", width: 393, height: 852, locale: locale), to: path).elements
            for (id, shown) in [("variant.text", year), ("variant.picker", year), ("own.text", hebrew), ("own.picker", hebrew)] {
                let one = try XCTUnwrap(elements.first { $0.id == id }, "\(id): \(elements)")
                let date = try XCTUnwrap(one.role == "picker" ? one.value : one.text, "\(one)")
                XCTAssertTrue(date.contains(shown), "\(locale) \(id): \(date)")
            }
        }
    }

    /// What UIKit draws and names is in the variant's language, as in an app
    /// launched with `-AppleLanguages (ur)` (a probe, iOS 27.2): the back
    /// button of a list with no title and a compact date picker are named in it, and the large title
    /// is in its face, Nastaliq in Urdu, narrower than the Arabic one of the
    /// same words, its first گ whole to the tip of its stroke. An English or Arabic session opened before is as it was
    /// after. Opt in as the tests above.
    func testUIKitsWordsAndFaceAreTheVariantsLanguages() throws {
        try optIn()
        let copy = try IOSHostTests.copyOfTasks()
        defer { try? FileManager.default.removeItem(at: IOSHostTests.scratch) }
        let screens = copy.appendingPathComponent("Sources/TasksApp/Screens.swift")
        var text = try String(contentsOf: screens, encoding: .utf8)
        for (from, to) in [
            ("        .navigationTitle(\"Tasks\")\n", ""),
            ("        .navigationTitle(item.title)\n", "        .navigationTitle(Text(verbatim: \"گیا دیکھ بھال\")).navigationBarTitleDisplayMode(.large)\n"),
            ("            Text(item.title).font(.title2)", "            DatePicker(selection: .constant(Date(timeIntervalSince1970: 1_700_000_000)), displayedComponents: .date) { Text(verbatim: \"x\") }.accessibilityIdentifier(\"on\")\n            Text(item.title).font(.title2)"),
        ] {
            XCTAssertTrue(text.contains(from), from)
            text = text.replacingOccurrences(of: from, with: to)
        }
        try text.write(to: screens, atomically: true, encoding: .utf8)
        let out = URL(fileURLWithPath: ProcessInfo.processInfo.environment["TIDE_KEEP_FRAMES"] ?? IOSHostTests.scratch.appendingPathComponent("frames").path)
        try FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)
        let hosts = try leased(copy, IOSHostTests.scratch)
        defer { hosts.close() }
        /// The frame's digest, the back button's name and the date picker's,
        /// the width of the title's ink in points, and the height of that in
        /// its last point: a stroke's tip, or the flat of one cut.
        func drawn(_ locale: String) throws -> (sha256: String, names: [String?], title: Double, tip: Double) {
            let path = out.appendingPathComponent("\(locale).png").path
            let capture = try Captures.capture(hosts, "detail", store: Variant("iphone-\(locale)", platform: "iPhone", width: 393, height: 852, locale: locale), to: path)
            let title = try XCTUnwrap(capture.elements.first { $0.id == "navigation-title" }, "\(capture.elements)").frame
            let pixels = try Pixels(path)
            let ink = try XCTUnwrap(IOSHostTests.ink(pixels, title))
            return (capture.sha256, [capture.elements.first { $0.role == "back" }?.label, capture.elements.first { $0.id == "on" }?.label],
                    ink.width, ink.tip)
        }
        let english = try drawn("en"), arabic = try drawn("ar"), urdu = try drawn("ur"), punjabi = try drawn("pa-Aran")
        XCTAssertEqual([english, arabic, urdu].map(\.names), [["Back", "Date Picker"], ["رجوع", "منتقي التاريخ"], ["پیچھے", "تاریخ چننے والا"]])
        XCTAssertLessThan(urdu.title, arabic.title * 0.9, "Nastaliq")
        XCTAssertEqual(punjabi.title, urdu.title, accuracy: 1, "Nastaliq in Pakistan's Punjabi too")
        XCTAssertLessThan(urdu.tip, 4, "a flat edge: گ cut at the title's side")
        XCTAssertLessThan(punjabi.tip, 4, "a flat edge: گ cut at the title's side")
        XCTAssertEqual(try drawn("ar").sha256, arabic.sha256, "Arabic after Urdu")
        XCTAssertEqual(try drawn("en").sha256, english.sha256, "English after Urdu")
        XCTAssertEqual(try drawn("ur").sha256, urdu.sha256, "Urdu after English")
    }

    /// A capture has the lines of the app a person opens in its language, a
    /// person's words, a sheet's date and a bar's title alike: as `Text`s of
    /// those styles have in an app launched `-AppleLanguages` (a probe, iOS
    /// 27.3). A language whose line is English's keeps English's, and English
    /// drawn after another every pixel. Opt in as the tests above.
    func testACapturesLinesAreThoseOfAnAppLaunchedInItsLanguage() throws {
        try optIn()
        defer { try? FileManager.default.removeItem(at: IOSHostTests.scratch) }
        let copy = try IOSHostTests.copyOfTasks(), out = IOSHostTests.scratch.appendingPathComponent("lines")
        let hosts = try SimulatorHosts { device in
            try Simulator.leased(device) { simulator in
                try IOSHost(package: copy, product: "TasksScenes", scratch: out.appendingPathComponent(device), simulator: simulator, byLanguage: true)
            }
        }
        defer { hosts.close() }
        func drawn(_ scenario: String, _ locale: String) throws -> Capture {
            let phone = Variant("iphone-\(locale)", platform: "iPhone", width: 393, height: 852, locale: locale)
            return try Captures.capture(hosts, scenario, store: phone, to: out.appendingPathComponent("\(scenario)-\(locale).png").path)
        }
        let first = try drawn("detail", "en")
        for (locale, line) in [("en", 20.3), ("he", 20.3), ("ar", 22.3), ("hi", 24.3), ("km", 27.3), ("vi", 22.3)] {
            let due = try XCTUnwrap(drawn("compose", locale).elements.first { $0.id == "compose.due" }, locale)
            XCTAssertEqual(due.frame[3], line, accuracy: 0.5, locale)
        }
        XCTAssertEqual(try drawn("detail", "en").sha256, first.sha256)
        // Sources that do not build leave English's app running: it draws
        // no Khmer, however often asked.
        let broken = copy.appendingPathComponent("Sources/TasksApp/Broken.swift")
        try Data("let broken: Int = \"\"\n".utf8).write(to: broken)
        for _ in 1...2 { XCTAssertThrowsError(try drawn("compose", "km")) }
    }

    /// Words drawn as they are take the room a string catalog's same words
    /// do in each language written in Nastaliq, where the root is typeset in
    /// its locale; and more, in the Arabic face, where it is not. In a bare
    /// view, in a `List`'s row and in the navigation title: UIKit hosts the
    /// last two, and tells them the language itself. In an English session,
    /// whose window the host gives no language. Opt in as the tests above.
    func testWordsAsTheyAreAreInNastaliqAsTheCatalogsAre() throws {
        try optIn()
        let locales = ["ur", "ks", "ks-Aran", "pa-Aran"], words = "پتنگ کی ڈور"
        let copy = try IOSHostTests.copyOfTasks()
        defer { try? FileManager.default.removeItem(at: IOSHostTests.scratch) }
        let screens = copy.appendingPathComponent("Sources/TasksApp/Screens.swift")
        let text = try String(contentsOf: screens, encoding: .utf8)
        // In the root's place: a stack inside the app's own is not drawn.
        let root = "        screens.sheet("
        XCTAssertTrue(text.contains(root))
        try (text.replacingOccurrences(of: root, with: "        Hands().sheet(") + """

            private struct Hands: View {
                private static let words = "\(words)"
                private static let catalog: Bundle = {
                    let strings = FileManager.default.temporaryDirectory.appendingPathComponent("hands.bundle")
                    for locale in \(locales) {
                        let table = strings.appendingPathComponent(locale + ".lproj")
                        try! FileManager.default.createDirectory(at: table, withIntermediateDirectories: true)
                        try! "\\"words\\" = \\"\\(words)\\";".write(to: table.appendingPathComponent("Localizable.strings"), atomically: true, encoding: .utf8)
                    }
                    return Bundle(url: strings)!
                }()

                var body: some View {
                    VStack(spacing: 0) {
                        ForEach(\(locales), id: \\.self) { locale in
                            HStack(spacing: 0) {
                                screen(locale + ".typeset").typesetInItsLocale()
                                screen(locale + ".plain")
                            }
                            .environment(\\.locale, Locale(identifier: locale))
                        }
                    }
                }

                private func screen(_ id: String) -> some View {
                    VStack(spacing: 0) {
                        Text("words", bundle: Self.catalog).fixedSize().accessibilityIdentifier(id + ".catalog")
                        Text(verbatim: Self.words).fixedSize().accessibilityIdentifier(id + ".bare")
                        NavigationStack {
                            // Two texts: a row's only one is read as wide as the row.
                            List {
                                HStack {
                                    Text(verbatim: Self.words).fixedSize().accessibilityIdentifier(id + ".row")
                                    Text(verbatim: "1")
                                }
                            }
                                .navigationTitle(Text(verbatim: Self.words)).navigationBarTitleDisplayMode(.inline)
                        }
                    }
                    .font(.system(size: 17))
                }
            }
            """).write(to: screens, atomically: true, encoding: .utf8)
        let scratch = IOSHostTests.scratch.appendingPathComponent("sim")
        let hosts = try leased(copy, scratch)
        defer { hosts.close() }
        for (platform, size) in [("iPhone", CGSize(width: 393, height: 852)), ("iPad", CGSize(width: 1032, height: 1376))] {
            let variant = Variant("\(platform)-en", platform: platform, width: size.width, height: size.height, locale: "en")
            let elements = try Captures.capture(hosts, "detail", store: variant, to: scratch.appendingPathComponent("\(platform).png").path).elements
            // The bars' titles, from the top, the typeset one on the left.
            let titles = elements.filter { $0.id.hasPrefix("navigation-title") && $0.text == words }.map(\.frame)
            let typeset = titles.filter { $0[0] < size.width / 2 }.sorted { $0[1] < $1[1] }, plain = titles.filter { $0[0] >= size.width / 2 }.sorted { $0[1] < $1[1] }
            XCTAssertEqual([typeset.count, plain.count], [locales.count, locales.count], "\(platform): \(elements)")
            guard typeset.count == locales.count, plain.count == locales.count else { continue }
            for (at, locale) in locales.enumerated() {
                func width(_ id: String) throws -> Double {
                    try XCTUnwrap(elements.first { $0.id == "\(locale).\(id)" }, "\(platform), \(locale).\(id): \(elements)").frame[2]
                }
                let catalog = try width("typeset.catalog")
                XCTAssertGreaterThan(try width("plain.bare"), catalog * 1.1, "\(platform), \(locale): the Arabic face is wider")
                XCTAssertEqual(try width("typeset.bare"), catalog, accuracy: 0.5, "\(platform), \(locale), bare")
                XCTAssertEqual(try width("typeset.row"), catalog, accuracy: 0.5, "\(platform), \(locale), a row")
                XCTAssertLessThan(typeset[at][2], plain[at][2] * 0.95, "\(platform), \(locale), the title")
            }
        }
    }

    /// Nastaliq's strokes rise and hang past the system's line: in the
    /// starter in Urdu, and in Punjabi of Pakistan, whose language UIKit
    /// hears by its code alone, each word's are in its own box, a button's
    /// and the large title's too, at each text size. Opt in as the tests above.
    func testNastaliqsStrokesAreInTheirWordsBoxesOnAnIPhone() throws {
        try nastaliq("iPhone", width: 393, height: 852)
    }

    func testNastaliqsStrokesAreInTheirWordsBoxesOnAnIPad() throws {
        try nastaliq("iPad", width: 1032, height: 1376)
    }

    private func nastaliq(_ platform: String, width: Double, height: Double) throws {
        try optIn()
        let copy = try IOSHostTests.copyInNastaliq()
        defer { try? FileManager.default.removeItem(at: IOSHostTests.scratch) }
        let hosts = try leased(copy, IOSHostTests.scratch.appendingPathComponent("sim"), product: "TideStarterScenes")
        defer { hosts.close() }
        let out = URL(fileURLWithPath: ProcessInfo.processInfo.environment["TIDE_KEEP_FRAMES"] ?? IOSHostTests.scratch.path)
        for (size, locale) in [("large", "ur"), ("accessibility3", "ur"), ("large", "pa-Aran")] {
            for scenario in ["list-loaded", "list-failure", "detail", "new-item"] {
                let variant = Variant("\(platform)-\(size)-\(locale)", platform: platform, width: width, height: height, textSize: size, locale: locale)
                let capture = try Captures.capture(hosts, scenario, store: variant, to: out.appendingPathComponent("\(variant.id)-\(scenario).png").path)
                XCTAssertEqual(try IOSHostTests.crossed(capture), [])
                for title in capture.elements where title.id == "navigation-title" {
                    XCTAssertLessThan(try XCTUnwrap(IOSHostTests.ink(Pixels(capture.path), title.frame)).tip, 4, "\(variant.id) \(scenario): گ cut at the title's side")
                }
            }
        }
    }

    /// A large title is one line, which no word is broken on: a short word
    /// in Nastaliq, whose line is taller than another script's, whole, a
    /// long one, cut, and a Latin one. Opt in as the tests above.
    func testALargeTitleOfOneWordIsBrokenInsideNone() throws {
        try optIn()
        // Joined by a mark that breaks no line, in the face of the short one.
        let words = ["ur": "گیا", "pa-Aran": "گیا", "ur-IN": Array(repeating: "گیا", count: 24).joined(separator: "\u{200C}"), "fr": "Bol"]
        let copy = try IOSHostTests.copy(saying: words)
        defer { try? FileManager.default.removeItem(at: IOSHostTests.scratch) }
        let hosts = try leased(copy, IOSHostTests.scratch.appendingPathComponent("sim"), product: "TideStarterScenes")
        defer { hosts.close() }
        for (locale, word) in words {
            let variant = Variant("title-\(locale)", platform: "iPhone", width: 393, height: 852, locale: locale)
            let elements = try Captures.capture(hosts, "list-loaded", store: variant, to: IOSHostTests.scratch.appendingPathComponent("\(variant.id).png").path).elements
            let title = try XCTUnwrap(elements.first { $0.id == "navigation-title" }, "\(elements)")
            XCTAssertEqual(title.text, word, locale)
            XCTAssertNil(title.broken, "\(locale): \(title)")
        }
    }

    /// The drawing of an app made from the code `tide-xcode help screens`
    /// gives (`IOSHostTests.copyWithHelpsDrawing`) stands in one frame on the
    /// iPhone in every state, whatever its words: loaded, loading, empty,
    /// failed, and with the undo bar an act brings; at the large size and at
    /// accessibility3; the windmill in light, a tool's figure in dark. Opt in
    /// as the tests above.
    func testTheHelpsDrawingStandsInOneFrameInEveryState() throws {
        try optIn()
        let copy = try IOSHostTests.copyWithHelpsDrawing()
        defer { try? FileManager.default.removeItem(at: IOSHostTests.scratch) }
        let scratch = IOSHostTests.scratch.appendingPathComponent("sim")
        let hosts = try leased(copy, scratch, product: "TideStarterScenes")
        defer { hosts.close() }
        for (size, dark) in [("large", false), ("accessibility3", false), ("large", true), ("accessibility3", true)] {
            let variant = Variant("iphone-\(size)-\(dark ? "tool" : "mill")", platform: "iPhone", width: 393, height: 852, dark: dark, textSize: size)
            /// Where the drawing's two marks are, from the top.
            func marks(_ scenario: String) throws -> [Double] {
                let png = scratch.appendingPathComponent("\(variant.id)-\(scenario).png").path
                _ = try Captures.capture(hosts, scenario, store: variant, to: png)
                let pixels = try Pixels(png)
                let rows: [Double] = (0..<852 * 2).map { Double($0) / 2 }
                let red = rows.filter { (y: Double) -> Bool in
                    guard let pixel = pixels.within(x: 6, y: y, width: 0.5, height: 0.5).first else { return false }
                    return pixel.red > 0.9 && pixel.green < 0.2 && pixel.blue < 0.2
                }
                return red.filter { !red.contains($0 - 0.5) }
            }
            let loaded = try marks("list-loaded")
            XCTAssertEqual(loaded.count, 2, "\(variant.id): \(loaded)")
            for state in ["list-loading", "list-empty", "list-failure", "delete-item"] {
                XCTAssertEqual(try marks(state), loaded, "\(variant.id): the drawing in \(state) and in list-loaded")
            }
        }
    }

    /// A bar's title longer than its line ends in an ellipsis, in Nastaliq
    /// as in Latin, and is `truncated`; one that fits is not. Large, larger
    /// and inline. Opt in as the tests above.
    func testALargeTitleCutOnItsLineIsTruncated() throws {
        try titlesCutOnTheirLine("large")
    }

    func testALargeTitleCutOnItsLineIsTruncatedAtAccessibility3() throws {
        try titlesCutOnTheirLine("accessibility3")
    }

    func testAnInlineTitleCutOnItsLineIsTruncated() throws {
        try titlesCutOnTheirLine("large", inline: true)
    }

    private func titlesCutOnTheirLine(_ size: String, inline: Bool = false) throws {
        try optIn()
        func long(_ word: String) -> String { Array(repeating: word, count: 12).joined() }
        let words = ["de": long("Gabel"), "ur-IN": long("گیا کام "), "pa-Aran": long("گیا کام "), "fr": "Bol", "ur": "گیا"]
        let copy = try IOSHostTests.copy(saying: words)
        defer { try? FileManager.default.removeItem(at: IOSHostTests.scratch) }
        if inline {
            let screens = copy.appendingPathComponent("Sources/TideStarterApp/Screens.swift")
            let text = try String(contentsOf: screens, encoding: .utf8), title = "            .navigationTitle(Text(StarterWord.items))\n"
            XCTAssertTrue(text.contains(title))
            try text.replacingOccurrences(of: title, with: title + "            .navigationBarTitleDisplayMode(.inline)\n").write(to: screens, atomically: true, encoding: .utf8)
        }
        let hosts = try leased(copy, IOSHostTests.scratch.appendingPathComponent("sim"), product: "TideStarterScenes")
        defer { hosts.close() }
        let out = URL(fileURLWithPath: ProcessInfo.processInfo.environment["TIDE_KEEP_FRAMES"] ?? IOSHostTests.scratch.path)
        for locale in words.keys.sorted() {
            let variant = Variant("title-\(inline ? "inline" : size)-\(locale)", platform: "iPhone", width: 393, height: 852, textSize: size, locale: locale)
            let elements = try Captures.capture(hosts, "list-loaded", store: variant, to: out.appendingPathComponent("\(variant.id).png").path).elements
            let title = try XCTUnwrap(elements.first { $0.id == "navigation-title" }, "\(elements)")
            XCTAssertEqual(title.truncated, !["fr", "ur"].contains(locale), "\(variant.id): \(title)")
            XCTAssertNil(title.broken, "\(variant.id): \(title)")
        }
    }

    /// The composer `tide-xcode help screens` gives a conversation, its code
    /// read from the help itself (`IOSHostTests.copyWithHelpsComposer`), is
    /// a `text_field` and a button, 44 pt or more each way on iPhone and
    /// iPad, at the large size and at accessibility3, which `target_size`
    /// passes, Send's disc level with the one line and larger at
    /// accessibility3, its name and its prompt in the variant's language, the prompt
    /// at 4.5:1 or more; SwiftUI's
    /// `TextField` in the same pill is laid out at its line, whatever its
    /// frame. Opt in as the tests above.
    func testTheHelpsComposerFieldAndSendAreAsTallAsThePill() throws {
        try optIn()
        let copy = try IOSHostTests.copyWithHelpsComposer()
        defer { try? FileManager.default.removeItem(at: IOSHostTests.scratch) }
        let scratch = IOSHostTests.scratch.appendingPathComponent("sim")
        let hosts = try leased(copy, scratch, product: "TideStarterScenes")
        defer { hosts.close() }
        for (platform, width, height) in [("iPhone", 393.0, 852.0), ("iPad", 1032, 1376)] {
            for (size, locale, prompt) in [("large", "en", "Reply"), ("accessibility3", "en", "Reply"), ("large", "zh-Hans", "回复")] {
                let variant = Variant("\(platform)-\(size)-\(locale)", platform: platform, width: width, height: height, textSize: size, locale: locale)
                let elements = try Captures.capture(hosts, "detail", store: variant, to: scratch.appendingPathComponent("\(variant.id).png").path).elements
                let bare = try XCTUnwrap(elements.first { $0.id == "bare" }, "\(elements)")
                let reply = try XCTUnwrap(elements.first { $0.id == "detail.reply" }, "\(elements)")
                XCTAssertEqual([reply.role, reply.label, reply.prompt], ["text_field", prompt, prompt], "\(variant.id)")
                func rgb(_ color: String?) throws -> UInt32 { try XCTUnwrap(color.flatMap { UInt32($0.dropFirst(), radix: 16) }, "\(reply)") }
                XCTAssertGreaterThanOrEqual(try TideHost.Pixels.contrast(rgb(reply.foreground), rgb(reply.background)), 4.5, "\(variant.id): its prompt reads: \(reply)")
                XCTAssertGreaterThanOrEqual(reply.frame[3], max(44, bare.frame[3]), "\(variant.id): as tall as the pill and its line: \(reply)")
                if size == "large" { XCTAssertLessThan(bare.frame[3], 44, "SwiftUI's at its line: \(bare)") }
                let send = try XCTUnwrap(elements.first { $0.id == "detail.send" }, "\(elements)")
                XCTAssertGreaterThanOrEqual(send.frame[2...].min() ?? 0, 44, "\(variant.id): \(send)")
                let disc = try sendDisc(send, field: reply, png: scratch.appendingPathComponent("\(variant.id).png").path)
                XCTAssertEqual(disc.midY, reply.frame[1] + reply.frame[3] / 2, accuracy: 1, "\(variant.id): level with the line: \(disc), \(reply)")
                if size == "large" { XCTAssertEqual(disc.width, 32, accuracy: 2, "\(variant.id)") } else { XCTAssertGreaterThan(disc.width, 40, "\(variant.id): grown with the text") }
            }
        }
    }

    /// The disc drawn in `send`'s frame, in points, checked to lie whole in
    /// the composer's shape: 2 pt outside its edge, all round, the picture
    /// shows the fill it shows between the field and Send.
    private func sendDisc(_ send: Element, field: Element, png: String, file: StaticString = #filePath, line: UInt = #line) throws -> CGRect {
        let pixels = try Pixels(png)
        func at(_ x: Double, _ y: Double) throws -> Pixels.RGB { try XCTUnwrap(pixels.within(x: x, y: y, width: 0.5, height: 0.5).first, "(\(x), \(y))", file: file, line: line) }
        let (left, top) = (send.frame[0].rounded(), send.frame[1].rounded())
        var disc = CGRect.null
        for y in stride(from: top, to: top + send.frame[3], by: 0.5) {
            for x in stride(from: left, to: left + send.frame[2], by: 0.5) {
                let color = try at(x, y)
                if color.blue - color.red > 0.4 { disc = disc.union(CGRect(x: x, y: y, width: 0.5, height: 0.5)) }
            }
        }
        XCTAssertFalse(disc.isNull, "no disc in \(send)", file: file, line: line)
        let fill = try at(send.frame[0] - 2, field.frame[1] + field.frame[3] / 2)
        for step in 0..<72 {
            let angle = Double(step) * .pi / 36, reach = disc.width / 2 + 2
            let round = try at(disc.midX + reach * cos(angle), disc.midY + reach * sin(angle))
            XCTAssertLessThan(max(abs(round.red - fill.red), abs(round.green - fill.green), abs(round.blue - fill.blue)), 0.02, "at \(step * 5)° round \(disc) the shape does not hold Send: \(round), \(fill)", file: file, line: line)
        }
        return disc
    }

    /// The help's composer holding a draft longer than its pill wraps it
    /// and grows with it, Send at the foot of its last line, at the large
    /// size and at accessibility3, on the iPad too there: no cut, at 44 pt
    /// or more, Send's disc whole in the shape. SwiftUI's
    /// one-line field over it, a `UITextField`, is marked `truncated`, which
    /// the rules judge in a thread's docked reply. Opt in as the tests above.
    func testTheHelpsComposerWrapsALongDraftAndAOneLineFieldIsMarkedCut() throws {
        try optIn()
        let draft = "Queen to h5. Merry Christmas to you and Ezra, and to all at home!"
        let copy = try IOSHostTests.copyWithHelpsComposer(draft: draft)
        defer { try? FileManager.default.removeItem(at: IOSHostTests.scratch) }
        let scratch = IOSHostTests.scratch.appendingPathComponent("sim")
        let hosts = try leased(copy, scratch, product: "TideStarterScenes")
        defer { hosts.close() }
        for (platform, width, height, size) in [("iPhone", 393.0, 852.0, "large"), ("iPhone", 393, 852, "accessibility3"), ("iPad", 1032, 1376, "accessibility3")] {
            let variant = Variant("\(platform)-\(size)-en", platform: platform, width: width, height: height, textSize: size, locale: "en")
            let elements = try Captures.capture(hosts, "detail", store: variant, to: scratch.appendingPathComponent("\(variant.id).png").path).elements
            let reply = try XCTUnwrap(elements.first { $0.id == "detail.reply" }, "\(elements)")
            XCTAssertEqual(reply.text, draft, "\(variant.id)")
            XCTAssertEqual(reply.truncated, false, "\(variant.id): wrapped whole: \(reply)")
            XCTAssertEqual(reply.multiline, true, "\(variant.id): \(reply)")
            XCTAssertGreaterThan(reply.frame[3], 60, "\(variant.id): two lines or more: \(reply)")
            let send = try XCTUnwrap(elements.first { $0.id == "detail.send" }, "\(elements)")
            XCTAssertGreaterThanOrEqual(send.frame[2...].min() ?? 0, 44, "\(variant.id): \(send)")
            _ = try sendDisc(send, field: reply, png: scratch.appendingPathComponent("\(variant.id).png").path)
            XCTAssertEqual(send.frame[1] + send.frame[3], reply.frame[1] + reply.frame[3], accuracy: 0.5, "\(variant.id): Send at the last line's foot: \(send), \(reply)")
            let bare = try XCTUnwrap(elements.first { $0.id == "bare" }, "\(elements)")
            XCTAssertEqual([bare.truncated, bare.multiline], [true, false], "\(variant.id): one line, cut: \(bare)")
        }
    }

    /// Lines scrolled up under the status bar, no bar of the app's over
    /// them, are blurred by the scroll edge iOS draws there (black on
    /// white read #F8F8F7 on #CFCFCF, 1.46:1, a QA trial of 0.1.220): they
    /// carry no color, in either appearance. A line at rest there in no
    /// scroll view, or scrolled there with the effect hidden, is drawn sharp
    /// and has its colors, as every line below the edge has. Opt in as the tests above.
    func testWordsTheStatusBarsScrollEdgeBlursCarryNoColor() throws {
        try optIn()
        let copy = try IOSHostTests.copyOfTasks()
        defer { try? FileManager.default.removeItem(at: IOSHostTests.scratch) }
        func edit(_ file: String, _ old: String, _ new: String) throws {
            let url = copy.appendingPathComponent("Sources/TasksApp/\(file)")
            let text = try String(contentsOf: url, encoding: .utf8)
            XCTAssertTrue(text.contains(old), old)
            try text.replacingOccurrences(of: old, with: new).write(to: url, atomically: true, encoding: .utf8)
        }
        try edit("Screens.swift", "    var body: some View {\n        // A new task, its due day", """
            var body: some View {
                switch state.path.last {
                case .detail("scrolled")?: Letter().defaultScrollAnchor(.bottom)
                case .detail("unblurred")?: if #available(iOS 26, *) { Letter().defaultScrollAnchor(.bottom).scrollEdgeEffectHidden(true, for: .all) }
                case .detail("over")?: Text(verbatim: "Line at rest").frame(maxHeight: .infinity, alignment: .top).ignoresSafeArea()
                default: app
                }
            }

            struct Letter: View {
                var body: some View {
                    ScrollView {
                        VStack(spacing: 24) {
                            ForEach(0..<60, id: \\.self) { Text(verbatim: "Line \\($0) of a long letter") }
                        }
                        .frame(maxWidth: .infinity)
                    }
                }
            }

            private var app: some View {
                // A new task, its due day
        """)
        try edit("Scenarios.swift", "        Scenario(\n            \"complete-task\",", ["scrolled", "unblurred", "over"].map {
            "        Scenario(\"\($0)\", \"A letter\", state: TasksState(path: [.detail(\"\($0)\")], list: .loaded(sample)), fixtures: loadsSample, expect: []),\n"
        }.joined() + "        Scenario(\n            \"complete-task\",")
        let scratch = IOSHostTests.scratch.appendingPathComponent("sim")
        let hosts = try leased(copy, scratch)
        defer { hosts.close() }
        for (platform, width, height) in [("iPhone", 393.0, 852.0), ("iPad", 1032, 1376)] {
            for dark in [false, true] {
                let (ink, ground) = dark ? ("#FFFFFF", "#000000") : ("#000000", "#FFFFFF")
                for (scenario, blurred) in [("scrolled", true), ("unblurred", false), ("over", false)] {
                    let variant = Variant("\(platform)-\(dark)", platform: platform, width: width, height: height, dark: dark, locale: "en")
                    let drawn = try Captures.capture(hosts, scenario, store: variant, to: scratch.appendingPathComponent("\(scenario)-\(variant.id).png").path)
                    let texts = drawn.elements.filter { $0.role == "text" }, said = "\(scenario), \(variant.id): \(texts.prefix(4))"
                    // Under the status bar: 62 pt high on this iPhone, 32 on this iPad.
                    let edge = platform == "iPhone" ? 62.0 : 32, top = texts.filter { $0.frame[1] < edge && $0.frame[1] >= 0 }
                    XCTAssertFalse(top.isEmpty, said)
                    for text in top { XCTAssertEqual([text.foreground, text.background], blurred ? [nil, nil] : [ink, ground], said) }
                    for text in texts where text.frame[1] >= edge && text.frame[1] + text.frame[3] <= height {
                        XCTAssertEqual([text.foreground, text.background], [ink, ground], said)
                    }
                }
            }
        }
    }
}
