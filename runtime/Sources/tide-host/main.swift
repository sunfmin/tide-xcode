import AppKit
import Foundation
import TideHost
import TideScene

/// `tide-host`: the macOS host of a prototype's scenes. Every subcommand
/// prints JSON on stdout; `serve` one reply per command line.
let usage = """
    usage: tide-host <serve|export|captures|replay|measure> [--package <dir>] [--product <name>] [--out <path>] [--samples <n>]

      serve     reads one command per line on stdin (HostCommand), answers one
                reply per line; reloads on every saved source
      export    prints the catalog: every scenario, generated from Swift
      captures  writes every scenario's finished frame in every variant to
                --out (default ./captures), with manifest.json binding each
                to its evidence
      replay    replays every scenario and prints what each means: its
                expectations and failures, the screens and run it reaches,
                the elements shown; to the file --out when given
      measure   times cold start, warm switches, PNG export and edit to
                visible frame on a copy of the package, and prints the
                report with its verdict; to the file --out when given

    The package defaults to the reference prototype, Examples/Tasks, and
    its product to TasksScenes.
    """

struct Options {
    var command = ""
    var package = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        .appendingPathComponent("Examples/Tasks")
    var product = "TasksScenes"
    var out: URL?
    var samples = 20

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
            case "--samples":
                guard let n = Int(value), n > 0 else { throw HostError.refused("--samples takes a positive number") }
                samples = n
            default: throw HostError.refused("no flag \(flag)\n\(usage)")
            }
        }
    }
}

func emit<T: Encodable>(_ value: T, pretty: Bool = true) {
    let encoder = JSONEncoder()
    encoder.outputFormatting = pretty ? [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes] : [.sortedKeys, .withoutEscapingSlashes]
    let data = (try? encoder.encode(value)) ?? Data("{\"error\":\"unencodable\"}".utf8)
    FileHandle.standardOutput.write(data + Data("\n".utf8))
}

/// Prints `value`, or writes it to `out` when given.
func emit<T: Encodable>(_ value: T, to out: URL?) throws {
    guard let out else { return emit(value) }
    let encoder = JSONEncoder()
    encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
    try FileManager.default.createDirectory(at: out.deletingLastPathComponent(), withIntermediateDirectories: true)
    try (encoder.encode(value) + Data("\n".utf8)).write(to: out, options: .atomic)
}

func fail(_ message: String) -> Never {
    emit(["error": message], pretty: false)
    exit(1)
}

@MainActor
func main() {
    let options: Options
    do { options = try Options(Array(CommandLine.arguments.dropFirst())) } catch { fail("\(error)") }
    let scratch = FileManager.default.temporaryDirectory.appendingPathComponent("tide-host-\(getpid())")
    defer { try? FileManager.default.removeItem(at: scratch) }
    do {
        switch options.command {
        case "serve":
            let host = try SceneHost(Builder(package: options.package, product: options.product), scratch: scratch)
            host.watch { report in emit(HostReply(reload: report), pretty: false) }
            emit(HostReply(catalog: host.module.catalog), pretty: false)
            Thread.detachNewThread {
                while let line = readLine() {
                    DispatchQueue.main.sync {
                        MainActor.assumeIsolated {
                            guard let command = try? JSONDecoder().decode(HostCommand.self, from: Data(line.utf8)) else {
                                let names = HostCommand.Name.allCases.map(\.rawValue).joined(separator: ", ")
                                return emit(HostReply(error: "not a command: \(line); commands are \(names)"), pretty: false)
                            }
                            emit(host.handle(command), pretty: false)
                        }
                    }
                }
                exit(0)
            }
            RunLoop.main.run()
        case "export":
            let host = try SceneHost(Builder(package: options.package, product: options.product), scratch: scratch)
            emit(host.module.catalog)
        case "captures":
            let host = try SceneHost(Builder(package: options.package, product: options.product), scratch: scratch)
            let out = options.out ?? URL(fileURLWithPath: FileManager.default.currentDirectoryPath).appendingPathComponent("captures")
            emit(try Captures.write(host, to: out))
        case "replay":
            let host = try SceneHost(Builder(package: options.package, product: options.product), scratch: scratch)
            try emit(try Replay.run(host), to: options.out)
        case "measure":
            try emit(try Measure(package: options.package, product: options.product, samples: options.samples).run(), to: options.out)
        default:
            fail(usage)
        }
    } catch {
        fail("\(error)")
    }
}

MainActor.assumeIsolated { main() }
