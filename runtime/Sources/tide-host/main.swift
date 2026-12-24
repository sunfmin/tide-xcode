import AppKit
import Foundation
import TideHost
import TideScene

/// `tide-host`: the macOS host of a prototype's scenes. Every subcommand
/// prints JSON on stdout; `serve` one reply per command line.
let usage = """
    usage: tide-host <build|serve|export|captures|draw|screenshots|replay|measure> [--package <dir>] [--product <name>]
           [--out <path>] [--plan <file>] [--variants <file>] [--scenario <id>] [--define <condition>] [--scratch-path <dir>] [--samples <n>]
           [--platform <macOS|iOS>] [--runtime <mac|simulator>] [--device <udid>[@<ssh host>]] [--host-build <json>]
           [--targets <iOS,iPadOS,macOS>] [--pool <host|live>]

      build     builds what `serve` runs on the same arguments, so the next
                starts at once, and prints one reply: the runtime it will
                draw on and, on the macOS host, its catalogs. It runs no
                app and holds no identifier of the iOS host's
      serve     reads one command per line on stdin (HostCommand), answers one
                reply per line; reloads on every saved source
      export    prints the catalog: every scenario, generated from Swift
      captures  writes every scenario's finished frame in every variant the
                host draws to --out (default ./captures), with manifest.json
                binding each to its evidence and its host and naming in
                `uncovered` each variant only the other host draws, none
                drawn here; with --variants <file> (a JSON array of
                Variant), in those variants in place of the catalog's, each
                drawn whole as a store screenshot is; with --targets, only
                the variants of those target platforms, drawn or uncovered;
                with --scenario <id>, given again for each, only those
                scenarios.
                The macOS host draws in a `draw` of its own, as the iOS
                host's app does: launched again when it ends or does not
                answer a command within 60 s, only that session at stake.
                Its stderr says where the run is, a JSON line as each
                phase begins and after each capture (Mark)
      draw      what captures runs to draw on the macOS host: answers as
                serve does on --library, the prototype's as built, its
                sources' digest --revision, and reloads nothing
      screenshots draws each shot --plan names (Screenshots.Plan JSON: its
                scenario, variant, scale and path), opaque, and prints what
                it took, to the file --out when given; a scenario the
                prototype does not declare is named in `unknown`, and
                nothing is drawn; a shot of a variant only the other host
                draws is named in `uncovered` with why, and not drawn
      replay    replays every scenario and prints what each means: its
                expectations and failures, the screens and run it reaches,
                the elements shown; to the file --out when given
      measure   times cold start, warm switches, PNG export and edit to
                visible frame on a copy of the package, and prints the
                report with its verdict; to the file --out when given

    A variant's platform alone picks its host (ADR 0016): this one renders
    macOS alone, and refuses an iPhone or iPad variant with the remedy.

    The package defaults to the reference prototype, Examples/Tasks, and
    its product to TasksScenes. --define builds the library with that
    compilation condition, --scratch-path into that directory.

    --platform iOS serves, captures, takes screenshots, replays and
    measures on the iOS host, which draws iPhone and iPad variants
    alone: the library and the iOS host's app built for iOS, signed for
    development with the credentials APPLE_DEV_P12_B64,
    APPLE_DEV_P12_PASSWORD and APPLE_DEV_TEAM (`rolesmith env
    apple-dev-signing -- tide-host …`), and run as an iOS app on this
    Mac with Apple silicon. Without them it stops with the fix; the
    macOS host never stands in for iOS. It stops at once, naming the
    fix, when this user has no session on the Mac's console: the app
    would get no window. A locked session shows it. It ends its app
    however it ends but SIGKILL, and takes back an identifier whose app
    outlived a tide-host killed so.

    --runtime picks where the iOS host's app runs: `mac`, as an iOS app
    on this Mac, signed, in this user's session on the console, locked
    or not; `simulator`, in iOS simulators leased from simhangar's pool
    (`simhangar --help`), of the newest iOS runtime installed, one at a
    time: unsigned, needing no signing credentials and no session on the
    console, its text growing with the text size. Each iPhone variant
    draws in an iPhone, each iPad variant in an iPad, one device class
    after another. Left out, `captures` runs
    in the simulators, and `serve`, `screenshots`, `replay` and
    `measure` on this Mac. Each capture records its runtime, `simulator`
    true in a simulator.

    --pool picks whose identifiers the iOS host's app takes on this Mac:
    `live` for what a person looks at, `host`, the default, for all else.
    Neither takes the other's, and each runs at most \(Pool.most) hosts at once.

    --host-build {"tool", "digest"} names the host build in every record
    it writes, as `host_build`: tide-xcode passes the one it built
    (docs/adr/0019-host-in-tide-xcode.md).

    --targets names the target platforms the project declares, comma
    separated: `captures` draws, and names uncovered, only their variants,
    so a project without iPadOS gets no iPad capture. In the simulators,
    the first of --variants starts its own device class's; without them,
    iPadOS without iOS starts the iPad's alone. tide-xcode passes its
    manifest's `platforms`.

    --device runs the iOS host's app on that iPhone or iPad instead of this
    Mac (with --platform iOS): signed for it, installed with `xcrun
    devicectl device install app` and launched with its console as the
    app's stdio. `<udid>@<ssh host>` reaches a device paired with another
    Mac over SSH. The device is unlocked, in developer mode, and listed by
    the team's profile.
    """

struct Options {
    var command = ""
    var package = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        .appendingPathComponent("Examples/Tasks")
    var product = "TasksScenes"
    var out: URL?
    var samples = 20
    var plan: URL?
    var variants: URL?
    /// The scenarios `captures` draws alone, when any is named.
    var scenarios: [String]?
    var arguments: [String] = []
    var platform = HostPlatform.macOS
    var device: Device?
    /// Where the iOS host's app runs, `mac` or `simulator`, when given.
    var runtime: String?
    var hostBuild: HostBuild?
    /// `draw`'s: the built library and its sources' digest.
    var library: URL?
    var revision: String?
    var targets: Set<String>?
    var pool = Pool.host

    init(_ arguments: [String]) throws {
        var rest = arguments[...]
        guard let command = rest.popFirst() else { throw HostError.refused(usage) }
        self.command = command
        while let flag = rest.popFirst() {
            guard let value = rest.popFirst() else { throw HostError.refused("\(flag) takes a value\n\(usage)") }
            switch flag {
            case "--package": package = URL(fileURLWithPath: value)
            case "--product": product = value
            case "--out": out = URL(fileURLWithPath: value)
            case "--library": library = URL(fileURLWithPath: value)
            case "--revision": revision = value
            case "--plan": plan = URL(fileURLWithPath: value)
            case "--variants": variants = URL(fileURLWithPath: value)
            case "--scenario": scenarios = (scenarios ?? []) + [value]
            case "--define": self.arguments += ["-Xswiftc", "-D\(value)"]
            case "--scratch-path": self.arguments += ["--scratch-path", value]
            case "--platform":
                guard let found = HostPlatform(rawValue: value) else { throw HostError.refused("--platform takes macOS or iOS") }
                platform = found
            case "--device": device = try Device(value)
            case "--runtime":
                guard ["mac", "simulator"].contains(value) else { throw HostError.refused("--runtime takes mac or simulator") }
                runtime = value
            case "--targets":
                let named = Set(value.split(separator: ",").map(String.init))
                let known = Set(Variant.devices.values.map(\.target))
                guard !named.isEmpty, named.isSubset(of: known) else { throw HostError.refused("--targets takes some of \(known.sorted().joined(separator: ", ")), comma separated") }
                targets = named
            case "--pool":
                guard let found = Pool(rawValue: value) else { throw HostError.refused("--pool takes host or live") }
                pool = found
            case "--host-build": hostBuild = try JSONDecoder().decode(HostBuild.self, from: Data(value.utf8))
            case "--samples":
                guard let n = Int(value), n > 0 else { throw HostError.refused("--samples takes a positive number") }
                samples = n
            // The languages macOS runs this process in, which it reads itself.
            case "-AppleLanguages": break
            default: throw HostError.refused("no flag \(flag)\n\(usage)")
            }
        }
    }
}

/// Prints `value` as one line of JSON, or several when `pretty`, with the
/// host build that made it, `host_build`, when given; writes it to the file
/// `out` instead when given.
func emit<T: Encodable>(_ value: T, pretty: Bool = true, by hostBuild: HostBuild? = nil, to out: URL? = nil) {
    let encoder = JSONEncoder()
    encoder.outputFormatting = pretty ? [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes] : [.sortedKeys, .withoutEscapingSlashes]
    let data = ((try? encoder.encode(Stamped(value, by: hostBuild))) ?? Data("{\"error\":\"unencodable\"}".utf8)) + Data("\n".utf8)
    guard let out else { return FileHandle.standardOutput.write(data) }
    do {
        try FileManager.default.createDirectory(at: out.deletingLastPathComponent(), withIntermediateDirectories: true)
        try data.write(to: out, options: .atomic)
    } catch {
        fail("cannot write \(out.path): \(error)")
    }
}

func fail(_ message: String) -> Never {
    emit(["error": message], pretty: false)
    exit(1)
}

@MainActor
func main() {
    _ = Mark.began
    let options: Options
    do { options = try Options(Array(CommandLine.arguments.dropFirst())) } catch { fail("\(error)") }
    let scratch = Scratch.directory
    Scratch.removeOnExit()
    // `draw` dies of its signal, which `MacHost` reads as another process's
    // doing; its directory is in that of the `captures` that runs it.
    if options.command != "draw" { _ = Signals.exit }
    /// The prototype, built and loaded: what every command but `measure` runs on.
    func loaded() throws -> SceneHost {
        try SceneHost(Builder(package: options.package, product: options.product, arguments: options.arguments), scratch: scratch)
    }
    /// The host of `--platform`, built and running; `ended` ends what it
    /// started. The macOS host never stands in for the iOS host.
    var ended: () -> Void = {}
    defer { ended() }
    func hosting(_ variants: [Variant] = []) throws -> any Hosting {
        // One session after another, each in an app started in its language.
        let byLanguage = ["captures", "screenshots"].contains(options.command)
        switch options.platform {
        case .macOS:
            guard byLanguage, let executable = Bundle.main.executableURL else { return try loaded() }
            let host = try MacHost(Builder(package: options.package, product: options.product, arguments: options.arguments), executable: executable, scratch: scratch)
            ended = { host.close() }
            return host
        case .iOS:
            if options.device == nil, IOSHost.inSimulator(options.command, asked: options.runtime) {
                let scratch = scratch.appendingPathComponent("ios")
                let hosts = try SimulatorHosts(targets: options.targets, variants: variants) { device in
                    try Simulator.leased(device) { simulator in
                        try IOSHost(package: options.package, product: options.product, arguments: options.arguments,
                                    scratch: scratch.appendingPathComponent(device), simulator: simulator, byLanguage: byLanguage)
                    }
                }
                ended = { hosts.close() }
                return hosts
            }
            let host = try IOSHost(package: options.package, product: options.product, arguments: options.arguments, scratch: scratch.appendingPathComponent("ios"), device: options.device, pool: options.pool, byLanguage: byLanguage)
            ended = { host.close() }
            return host
        }
    }
    /// Says `host` is ready, then answers each command line until the input
    /// ends, and this process with it.
    func serve(_ host: any Hosting) {
        var ready = HostReply(catalog: host.catalog)
        ready.runtime = (host as? IOSHost)?.runtime ?? (host as? SimulatorHosts)?.runtime ?? .current
        CommandLoop.emit(ready)
        CommandLoop.start { host.handle($0) }
        RunLoop.main.run()
    }
    do {
        if options.device != nil, options.platform != .iOS {
            throw HostError.refused("--device runs the iOS host's app on a device: give it with --platform iOS")
        }
        if options.runtime != nil, options.platform != .iOS || options.device != nil {
            throw HostError.refused("--runtime picks where the iOS host's app runs on this Mac: give it with --platform iOS and no --device")
        }
        switch options.command {
        case "build":
            guard options.device == nil, options.runtime != "simulator" else {
                throw HostError.refused("build prepares the hosts that run on this Mac: give it no --device and no --runtime simulator")
            }
            switch options.platform {
            case .macOS:
                CommandLoop.emit(try loaded().handle(HostCommand(.catalog)))
            case .iOS:
                var reply = HostReply()
                reply.runtime = try IOSHost.prepare(package: options.package, product: options.product, arguments: options.arguments, scratch: scratch.appendingPathComponent("ios"), pool: options.pool)
                CommandLoop.emit(reply)
            }
        case "serve":
            // The iOS host's app ends with its input, which ends with this
            // process.
            let host = try hosting()
            host.watch { report in CommandLoop.emit(HostReply(reload: report)) }
            serve(host)
        case "draw":
            guard let library = options.library, let revision = options.revision else { fail("draw takes --library <file> and --revision <digest>") }
            CrashAccount.arm()
            do {
                serve(try SceneHost(Builder(package: options.package, product: options.product), scratch: scratch, built: (library, revision)))
            } catch {
                var reply = HostReply(error: "\(error)")
                reply.fault = error as? ModuleFault
                CommandLoop.emit(reply)
                exit(1)
            }
        case "export":
            emit(try loaded().module.catalog)
        case "captures":
            let out = options.out ?? URL(fileURLWithPath: FileManager.default.currentDirectoryPath).appendingPathComponent("captures")
            let given = try options.variants.map { try JSONDecoder().decode([Variant].self, from: Data(contentsOf: $0)) }
            emit(try Captures.write(try hosting(given ?? []), to: out, by: options.hostBuild, variants: given, targets: options.targets, scenarios: options.scenarios), by: options.hostBuild)
        case "screenshots":
            guard let plan = options.plan else { fail("screenshots takes --plan <file>") }
            let shots = try JSONDecoder().decode(Screenshots.Plan.self, from: Data(contentsOf: plan))
            emit(try Screenshots.take(try hosting(), shots), by: options.hostBuild, to: options.out)
        case "replay":
            emit(try Replay.run(try hosting()), by: options.hostBuild, to: options.out)
        case "measure":
            emit(try Measure(package: options.package, product: options.product, samples: options.samples, platform: options.platform).run(), by: options.hostBuild, to: options.out)
        default:
            fail(usage)
        }
    } catch let fault as ModuleFault {
        // Typed, for tide-xcode to name the fix (`outdated_runtime`,
        // `outdated_tool`).
        emit(fault, pretty: false)
        exit(1)
    } catch {
        fail("\(error)")
    }
}

MainActor.assumeIsolated { main() }
