import Foundation

@testable import TideHost

// `tide-host-sim <seed>`: truefit's simulation of the iOS host's app
// lifecycle (truefit.toml `[sim]`, `truefit sim --help`). Two runs of the iOS
// host take, launch under and give up two identifiers through the real
// `Claims`, in its own directory, each step one action of
// models/IOSAppLifecycle.tla chosen from the seed, a signal and SIGKILL among
// them. The processes and apps are the simulation's: a run's pid is 100 + its
// number, its app's 1000 + its number. One JSON line a step, the model's
// variables as its state; then the verdict.

/// SplitMix64: the one random source, seeded by the seed.
struct Random {
    var state: UInt64
    mutating func below(_ n: Int) -> Int {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return Int((z ^ (z >> 31)) % UInt64(n))
    }
}

struct State: Encodable {
    struct Claim: Encodable { var owner: Int, app: Bool }
    var phase: [String], alive: [Bool], exiting: [Bool], swept: [Bool], id: [Int]
    var left: [[Bool]], open: [String], app: [String], claim: [Claim]
}

struct Line: Encodable {
    var step: Int, event: String, state: State, checked: [String]
}

struct Verdict: Encodable {
    var verdict = "pass", invariant: String?, step: Int?
}

@MainActor
final class World {
    let runs = [1, 2]
    let bundleIDs = Array(Pool.host.bundleIDs.prefix(2))
    let directory: URL
    var phase = ["start", "start"], alive = [true, true], exiting = [false, false], swept = [false, false]
    var id = [0, 0], left = [[true, true], [true, true]], open = ["none", "none"], app = ["none", "none"]

    init(_ directory: URL) { self.directory = directory }

    func pid(_ r: Int) -> Int32 { Int32(100 + r) }
    func appPID(_ r: Int) -> Int32 { Int32(1000 + r) }
    func bundle(_ r: Int) -> String { bundleIDs[id[r - 1] - 1] }
    /// The run whose app runs under the identifier numbered `i`.
    func running(_ i: Int) -> Int? { runs.first { id[$0 - 1] == i && app[$0 - 1] == "running" } }

    /// The real claims, made for run `r`, on this world's processes and apps.
    func claims(_ r: Int) -> Claims {
        var claims = Claims(directory: directory)
        claims.me = pid(r)
        claims.alive = { [unowned self] pid in runs.contains { self.pid($0) == pid && alive[$0 - 1] } }
        claims.app = { [unowned self] bundleID in
            bundleIDs.firstIndex(of: bundleID).flatMap { running($0 + 1) }.map(appPID)
        }
        let end: (Int32) -> Void = { [unowned self] pid in
            for r in runs where appPID(r) == pid && app[r - 1] == "running" { app[r - 1] = "ended" }
        }
        claims.end = { pid, _ in end(pid) }
        claims.kill = end
        return claims
    }

    var state: State {
        let all = claims(1).all()
        let claim = bundleIDs.map { bundleID in
            all[bundleID].map { held in State.Claim(owner: runs.first { pid($0) == held.owner } ?? 0, app: held.app != nil) }
                ?? State.Claim(owner: 0, app: false)
        }
        return State(phase: phase, alive: alive, exiting: exiting, swept: swept, id: id, left: left, open: open, app: app, claim: claim)
    }

    func ended(_ r: Int) -> Bool { !alive[r - 1] || ["closed", "refused", "failed"].contains(phase[r - 1]) }

    /// models/IOSAppLifecycle.tla's `IOSAppEndsWithItsRun`: once a run has
    /// ended, its app has ended or its identifier is free for take-back by
    /// the next run: no claim, an owner gone, or an owner not launched
    /// under it yet.
    func endsWithItsRun(_ state: State) -> Bool {
        runs.allSatisfy { r in
            guard ended(r), app[r - 1] == "running" else { return true }
            let held = state.claim[id[r - 1] - 1]
            return held.owner == 0 || !alive[held.owner - 1] || !held.app
        }
    }

    /// Each action enabled now, by name, with what it does: the model's.
    func actions() -> [(event: String, fault: Bool, run: () -> Void)] {
        var enabled: [(String, Bool, () -> Void)] = []
        for r in runs {
            let i = r - 1
            func add(_ name: String, fault: Bool = false, _ body: @escaping () -> Void) { enabled.append(("\(name)(\(r))", fault, body)) }
            if open[i] == "pending" {
                add("AppUp") { [self] in
                    if running(id[i]) != nil { open[i] = "refused" } else { (open[i], app[i]) = ("up", "running") }
                }
            }
            guard alive[i] else { continue }
            switch phase[i] {
            case "start":
                add("Take") { [self] in
                    let candidates = bundleIDs.indices.filter { left[i][$0] }.map { bundleIDs[$0] }
                    switch claims(r).take(candidates) {
                    case .taken(let taken, _, _): (id[i], phase[i]) = (bundleIDs.firstIndex(of: taken)! + 1, "taken")
                    case .held: phase[i] = "refused"
                    }
                }
            case "taken": add("OpenStart") { [self] in (phase[i], open[i]) = ("opening", "pending") }
            case "opening" where open[i] == "up": add("Opened") { [self] in phase[i] = "launched" }
            case "opening" where open[i] == "refused":
                add("OpenRefused") { [self] in
                    claims(r).release(bundle(r))
                    left[i][id[i] - 1] = false
                    (id[i], open[i], phase[i]) = (0, "none", "start")
                }
            case "launched":
                add("Record") { [self] in
                    claims(r).launched(bundle(r), app: appPID(r))
                    phase[i] = "recorded"
                }
                add("LaunchFails", fault: true) { [self] in
                    app[i] = "ended"
                    claims(r).release(bundle(r))
                    phase[i] = "failed"
                }
            case "recorded":
                add("Close") { [self] in
                    app[i] = "ended"
                    claims(r).release(bundle(r))
                    phase[i] = "closed"
                }
            default: break
            }
            if !exiting[i] {
                if ["recorded", "closed", "refused", "failed"].contains(phase[i]) { add("Exit") { [self] in exiting[i] = true } }
                add("Signal", fault: true) { [self] in exiting[i] = true }
            }
            if exiting[i], !swept[i] {
                add("EndAll") { [self] in
                    claims(r).endAll()
                    swept[i] = true
                }
            }
            if swept[i] { add("Die") { [self] in alive[i] = false } }
            add("Kill", fault: true) { [self] in alive[i] = false }
        }
        return enabled
    }
}

guard CommandLine.arguments.count == 2, let seed = UInt64(CommandLine.arguments[1]) else {
    FileHandle.standardError.write(Data("usage: tide-host-sim <seed>\n".utf8))
    exit(2)
}
MainActor.assumeIsolated { simulate(seed) }

/// Runs the seed, saying each step, then the verdict.
@MainActor
func simulate(_ seed: UInt64) {
    let directory = FileManager.default.temporaryDirectory.appendingPathComponent("tide-host-sim-\(UUID().uuidString)")
    let world = World(directory)
    var random = Random(state: seed)
    let encoder = JSONEncoder()
    encoder.outputFormatting = .sortedKeys
    func say(_ value: some Encodable) { print(String(decoding: try! encoder.encode(value), as: UTF8.self)) }

    var step = 0
    var verdict = Verdict()
    // A fault is one choice in eight, so most runs reach their way out.
    while step < 200 {
        let enabled = world.actions()
        if enabled.isEmpty { break }
        let weighted = enabled.flatMap { action in Array(repeating: action, count: action.fault ? 1 : 7) }
        let action = weighted[random.below(weighted.count)]
        action.run()
        step += 1
        let state = world.state
        let about = world.runs.contains { world.ended($0) && world.app[$0 - 1] != "none" }
        say(Line(step: step, event: action.event, state: state, checked: about ? ["ios-app-ends-with-its-run"] : []))
        if !world.endsWithItsRun(state) {
            verdict = Verdict(verdict: "fail", invariant: "ios-app-ends-with-its-run", step: step)
            break
        }
}
try? FileManager.default.removeItem(at: directory)
say(verdict)
}
