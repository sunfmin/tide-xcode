#if os(macOS)
import CryptoKit
import Foundation
import TideScene

/// The performance budget of ADR 0002, measured on this host: cold start,
/// warm switches of screen and state, PNG export and saved edit to visible
/// frame, each from a monotonic timestamp at the input to the frame drawn
/// or the file written. Edits are made to a copy of the package, kept in
/// the user's cache so its build stays warm between runs; the package
/// itself is never written. Any prototype is measured whose views write a
/// label its first list scenario shows and whose state is a struct
/// (`EditPlan`): the reference prototype, every app `tide-xcode new`
/// writes, and the apps grown from them.
public struct Measure {
    public var package: URL
    public var product: String
    public var samples: Int
    /// The host measured: the macOS host, or the iOS host's app.
    public var platform: HostPlatform

    /// ADR 0002's targets, in milliseconds.
    public static let budget = ["switch_screen": 100.0, "switch_state": 100.0, "png": 500.0, "edit_to_visible": 3000.0]

    public init(package: URL, product: String, samples: Int, platform: HostPlatform = .macOS) {
        self.package = package.standardizedFileURL
        self.product = product
        self.samples = samples
        self.platform = platform
    }

    public struct Stats: Codable, Equatable {
        public var count: Int
        public var failures: Int
        public var median: Double
        public var p95: Double
        public var min: Double
        public var max: Double
        public var samples: [Double]

        /// Nearest-rank percentiles of `samples`, in milliseconds.
        public init(_ samples: [Double], failures: Int = 0) {
            let sorted = samples.sorted()
            func rank(_ p: Double) -> Double {
                sorted.isEmpty ? 0 : sorted[Swift.max(0, Int((p * Double(sorted.count)).rounded(.up)) - 1)]
            }
            count = samples.count
            self.failures = failures
            median = rank(0.5)
            p95 = rank(0.95)
            min = sorted.first ?? 0
            max = sorted.last ?? 0
            self.samples = samples.map { ($0 * 10).rounded() / 10 }
        }

        /// True when every sample was taken and the p95 is within `budget`, in milliseconds.
        public func meets(_ budget: Double) -> Bool {
            failures == 0 && count > 0 && p95 <= budget
        }
    }

    public struct Edit: Codable, Equatable {
        public var edit: String
        public var ms: Double
        public var buildSeconds: Double
        public var visible: Bool
        public var sessions: [ReloadReport.Outcome]
        public var error: String?
    }

    public struct Report: Codable {
        /// The host measured.
        public var platform: HostPlatform
        /// The runtime the iOS host's app reported; none for the macOS host.
        public var runtime: HostRuntime?
        public var machine: String
        public var os: String
        public var workspace: String
        /// The first build of the copy, before anything is timed.
        public var firstBuildSeconds: Double
        public var coldStart: Stats
        public var switchScreen: Stats
        public var switchState: Stats
        public var png: Stats
        public var editToVisible: Stats
        public var edits: [Edit]
        public var budget: [String: Double]
        /// Each budgeted measure, true when its p95 is within budget.
        public var met: [String: Bool]
        /// Each budgeted measure not met, with its p95 and its budget: the
        /// verdict, empty when the whole budget is met.
        public var over: [String]
        public var notes: [String]
    }

    /// Runs `body` with a new directory of its own for the frames it
    /// writes, and removes it, files included, however `body` ends: the
    /// measurement leaves no image behind (ADR 0002).
    static func withFrames<T>(_ body: (URL) throws -> T) throws -> T {
        let frames = FileManager.default.temporaryDirectory.appendingPathComponent("tide-measure-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: frames, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: frames) }
        return try body(frames)
    }

    @MainActor
    public func run() throws -> Report {
        try Measure.withFrames { try run(frames: $0) }
    }

    @MainActor
    func run(frames: URL) throws -> Report {
        let (root, copy) = try mirror()
        let firstBuild: Double
        let host: any Hosting
        var runtime: HostRuntime?
        switch platform {
        case .macOS:
            firstBuild = try Builder(package: copy, product: product).build().seconds
            host = try SceneHost(Builder(package: copy, product: product), scratch: root.appendingPathComponent("loads"))
        case .iOS:
            let ios = try IOSHost(package: copy, product: product, scratch: root.appendingPathComponent("ios-\(getpid())"))
            (firstBuild, runtime, host) = (ios.buildSeconds, ios.runtime, ios)
        }
        defer { (host as? IOSHost)?.close() }
        let cold = try coldStarts(copy, frame: frames.appendingPathComponent("cold.png").path)
        let scenarios = host.catalog.scenarios
        func first(_ screen: String) -> String? { scenarios.first { $0.screen == screen }?.id }
        guard let list = first("list"), let other = scenarios.first(where: { $0.screen == "list" && $0.id != list })?.id,
              let detail = scenarios.first(where: { $0.screen != "list" })?.id
        else { throw HostError.refused("measuring needs two scenarios of the screen `list` and one of another screen") }
        for (id, scenario) in [("a", list), ("b", detail)] {
            if let error = host.handle(HostCommand(.open, session: id, scenario: scenario)).error { throw HostError.refused(error) }
        }
        let switchScreen = repeatCommand(host) { HostCommand(.scenario, session: "a", scenario: $0 % 2 == 0 ? detail : list) }
        let switchState = repeatCommand(host) { HostCommand(.scenario, session: "a", scenario: $0 % 2 == 0 ? other : list) }
        let frame = frames.appendingPathComponent("frame.png").path
        let png = repeatCommand(host) { _ in HostCommand(.capture, session: "a", path: frame) }
        let edits = try editLoop(host, copy: copy, frame: frame)
        let viewEdits = edits.filter { $0.edit.hasPrefix("view") }
        let editStats = Stats(viewEdits.filter(\.visible).map(\.ms), failures: viewEdits.filter { !$0.visible }.count)
        var met: [String: Bool] = [:]
        var over: [String] = []
        for (name, stats) in [("switch_screen", switchScreen), ("switch_state", switchState), ("png", png), ("edit_to_visible", editStats)] {
            let budget = Measure.budget[name]!
            met[name] = stats.meets(budget)
            if met[name] == false {
                over.append("\(name): p95 \((stats.p95 * 10).rounded() / 10) ms of \(stats.count) samples, \(stats.failures) failed, over \(Int(budget)) ms")
            }
        }
        return Report(
            platform: platform, runtime: runtime,
            machine: Measure.machine(), os: ProcessInfo.processInfo.operatingSystemVersionString,
            workspace: root.path, firstBuildSeconds: firstBuild, coldStart: cold,
            switchScreen: switchScreen, switchState: switchState, png: png, editToVisible: editStats, edits: edits,
            budget: Measure.budget, met: met, over: over,
            notes: platform == .macOS ? [
                "cold start: a new `tide-host serve` process, to its first frame written as PNG; it includes SwiftPM's up-to-date check of the prototype",
                "warm switches and PNG: in one host process, two sessions open, from the command read to the frame drawn or the file written",
                "edit to visible: from the save of a source in the copy to the reloaded frame written, its digest changed; the reload is started by the file watcher",
                "no remote transport is measured here (ADR 0004)",
            ] : [
                "cold start: a new `tide-host serve --platform iOS` process, to its first frame written as PNG: SwiftPM's up-to-date check of the library and the app for iOS, development signing, the app's launch as an iOS app",
                "warm switches and PNG: two sessions open in the iOS host's app, from the command read on the Mac to its reply read back over the app's stdio; a PNG is drawn in the app and written on the Mac",
                "edit to visible: from the save of a source in the copy to the frame of the relaunched app written, its digest changed: build for iOS, signing, relaunch and each session opened again on its run",
                "no remote transport is measured here (ADR 0004)",
            ]
        )
    }

    /// The package's copy in the user's cache, with whatever it depends on
    /// by path: the nearest directory above it holding a Package.swift.
    func mirror() throws -> (root: URL, package: URL) {
        var root = package.deletingLastPathComponent()
        while root.path != "/", !FileManager.default.fileExists(atPath: root.appendingPathComponent("Package.swift").path) {
            root = root.deletingLastPathComponent()
        }
        if root.path == "/" { root = package }
        // The copy keeps the root's own name: SwiftPM names a package by its
        // directory, and a dependency by path names it so.
        let copies = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("tide-xcode/measure")
        let tag = Measure.tag(root.path)
        let cache = copies.appendingPathComponent("\(tag)/\(root.lastPathComponent)")
        try FileManager.default.createDirectory(at: cache, withIntermediateDirectories: true)
        try MeasureCache.record(copies.appendingPathComponent(tag), source: root.path)
        MeasureCache.evict(copies, keeping: tag)
        let synced = try Command.run(["rsync", "-a", "--delete", "--exclude", ".build", "--exclude", ".swiftpm", root.path + "/", cache.path + "/"])
        guard synced.status == 0 else { throw HostError.build("rsync failed: \(synced.output)") }
        let relative = String(package.path.dropFirst(root.path.count))
        return (cache, URL(fileURLWithPath: cache.path + relative))
    }

    /// New host processes, each timed from its start to its first PNG.
    func coldStarts(_ copy: URL, frame: String) throws -> Stats {
        guard let executable = Bundle.main.executableURL, Scratch.isHost(named: executable.lastPathComponent) else {
            return Stats([], failures: 0)
        }
        var times: [Double] = []
        var failures = 0
        for _ in 0..<Swift.min(samples, 5) {
            let start = Monotonic.now()
            let process = Process()
            process.executableURL = executable
            process.arguments = ["serve", "--package", copy.path, "--product", product, "--platform", platform.rawValue]
            let input = Pipe(), output = Pipe()
            process.standardInput = input
            process.standardOutput = output
            try process.run()
            let reader = Lines(output.fileHandleForReading)
            var ok = false
            if let line = reader.next(),
               let first = try? JSONDecoder().decode(HostReply.self, from: Data(line.utf8)).catalog?.scenarios.first?.id {
                ok = true
                for command in [HostCommand(.open, session: "a", scenario: first), HostCommand(.capture, session: "a", path: frame)] {
                    input.fileHandleForWriting.write(try JSONEncoder().encode(command) + Data("\n".utf8))
                    let reply = reader.next().flatMap { try? JSONDecoder().decode(HostReply.self, from: Data($0.utf8)) }
                    if reply == nil || reply?.error != nil { ok = false }
                }
            }
            let elapsed = Monotonic.since(start)
            try? input.fileHandleForWriting.close()
            process.waitUntilExit()
            if ok { times.append(elapsed) } else { failures += 1 }
        }
        return Stats(times, failures: failures)
    }

    @MainActor
    func repeatCommand(_ host: any Hosting, _ command: (Int) -> HostCommand) -> Stats {
        var times: [Double] = []
        var failures = 0
        for i in 0..<samples {
            let reply = host.handle(command(i))
            if reply.error == nil { times.append(reply.ms) } else { failures += 1 }
        }
        return Stats(times, failures: failures)
    }

    /// Saves edits to the copy, each timed to the reloaded frame: view
    /// edits, then one state edit the running sessions can keep and one
    /// they cannot; then puts the sources back.
    @MainActor
    func editLoop(_ host: any Hosting, copy: URL, frame: String) throws -> [Edit] {
        // What the measured frame draws first, then what its scene
        // declares: an edit to a label it does not draw is never visible.
        let drawn = host.handle(HostCommand(.controls, session: "a")).controls?
            .filter { !$0.traits.contains("offscreen") }.map(\.label) ?? []
        let declared = host.handle(HostCommand(.inspect, session: "a")).session?.semantics.map(\.label) ?? []
        let shown = drawn + declared.filter { !drawn.contains($0) }
        let plan = try EditPlan(copy, product: product, shown: shown)
        defer { plan.restore() }
        var reports: [ReloadReport] = []
        host.watch { reports.append($0) }
        var previous = host.handle(HostCommand(.capture, session: "a", path: frame)).capture?.sha256
        var edits: [Edit] = []
        let steps = (0..<Swift.max(3, Swift.min(samples, 10))).map { ("view \($0 + 1): the label \(plan.label)…", plan.view($0)) }
            + [("state: an optional field added", plan.compatible), ("state: a required field added", plan.incompatible), ("restore", plan.original)]
        for (name, edit) in steps {
            let start = Monotonic.now()
            try edit()
            let deadline = Date().addingTimeInterval(120)
            while reports.isEmpty, Date() < deadline { RunLoop.main.run(mode: .default, before: Date().addingTimeInterval(0.002)) }
            guard let report = reports.popLast() else {
                edits.append(Edit(edit: name, ms: Monotonic.since(start), buildSeconds: 0, visible: false, sessions: [], error: "no reload within 120s"))
                continue
            }
            let capture = host.handle(HostCommand(.capture, session: "a", path: frame)).capture
            let ms = Monotonic.since(start)
            edits.append(Edit(
                edit: name, ms: ms, buildSeconds: report.buildSeconds,
                visible: capture != nil && capture?.sha256 != previous, sessions: report.sessions, error: report.error
            ))
            previous = capture?.sha256
            reports.removeAll()
        }
        return edits
    }

    /// A short digest of `path`: two packages of one name, in two places,
    /// are copied apart.
    static func tag(_ path: String) -> String {
        SHA256.hash(data: Data(path.utf8)).prefix(4).map { String(format: "%02x", $0) }.joined()
    }

    static func machine() -> String {
        var size = 0
        sysctlbyname("hw.model", nil, &size, nil, 0)
        var model = [CChar](repeating: 0, count: size)
        sysctlbyname("hw.model", &model, &size, nil, 0)
        return String(cString: model)
    }
}

/// The edits the measurement saves to the copy of a prototype's app
/// library, `Sources/<Name>App` for the product `<Name>Scenes`, each found
/// through the scenes rather than by the starter's text: the view edit
/// renames a label the measured session shows (`Text("<label>"`,
/// `Button("<label>"`, `Label("<label>"` or `navigationTitle("<label>"`),
/// the first a view of the library writes so of the labels its frame draws,
/// then of those its scene declares; the
/// state edits add a field to the state type the prototype's
/// `screen(of:)` takes. Each is written whole and renamed over the file,
/// as an editor saves.
struct EditPlan {
    let screens: URL
    let model: URL
    let screensText: String
    let modelText: String
    /// The view's text the view edits rename, `Text("Add"` say.
    let label: String
    /// The state type's opening line, which the state edits add a field
    /// after.
    let field: String

    /// The views that name a label by its literal.
    static let views = ["Text(", "Button(", "Label(", "navigationTitle("]

    init(_ package: URL, product: String, shown labels: [String]) throws {
        let name = product.hasSuffix("Scenes") ? String(product.dropLast("Scenes".count)) : product
        let library = package.appendingPathComponent("Sources/\(name)App")
        let files = FileManager.default.enumerator(at: library, includingPropertiesForKeys: nil)?.allObjects as? [URL] ?? []
        let sources = files.filter { $0.pathExtension == "swift" }.sorted { $0.path < $1.path }
            .compactMap { url in (try? String(contentsOf: url, encoding: .utf8)).map { (url, $0) } }
        let anchors = labels.filter { !$0.isEmpty }.flatMap { label in EditPlan.views.map { "\($0)\"\(label)\"" } }
        let view = anchors.lazy.compactMap { anchor in sources.first { $0.1.contains(anchor) }.map { ($0, anchor) } }.first
        let state = EditPlan.stateDeclaration(sources)
        guard let ((screens, screensText), label) = view, let ((model, modelText), field) = state else {
            let missing = [
                view == nil ? "a view writing one of the labels its first list scenario shows (\(labels.map { "`\($0)`" }.joined(separator: ", "))) as `Text(\"<label>\"`, `Button(\"<label>\"`, `Label(\"<label>\"` or `navigationTitle(\"<label>\"`" : nil,
                state == nil ? "the declaration of the state type its `screen(of:)` takes" : nil,
            ].compactMap { $0 }
            throw HostError.refused("the measurement edits the app library \(library.path): it needs \(missing.joined(separator: ", and "))")
        }
        (self.screens, self.screensText, self.label) = (screens, screensText, label)
        (self.model, self.modelText, self.field) = (model, modelText, field)
    }

    /// The file declaring the state type `screen(of:)` takes, and the line
    /// that opens its declaration.
    static func stateDeclaration(_ sources: [(URL, String)]) -> ((URL, String), String)? {
        let signature = #/static func screen\(of \w+: (\w+)\)/#
        guard let type = sources.lazy.compactMap({ try? signature.firstMatch(in: $0.1)?.1 }).first else { return nil }
        // The line opening `struct <type>`, whatever comes before (`public`)
        // and after (conformances, generics) it.
        guard let line = try? Regex("(?m)^.*\\bstruct \(type)\\b.*\\{\n") else { return nil }
        for source in sources {
            if let match = try? line.firstMatch(in: source.1) { return (source, String(source.1[match.range])) }
        }
        return nil
    }

    /// Saves `file` as its original text with `old` replaced by `new`.
    private func save(_ file: URL, _ text: String, _ old: String, _ new: String) -> () throws -> Void {
        { try text.replacingOccurrences(of: old, with: new).write(to: file, atomically: true, encoding: .utf8) }
    }

    func view(_ n: Int) -> () throws -> Void { save(screens, screensText, label, label.dropLast() + " \(n + 1)\"") }
    var compatible: () throws -> Void { save(model, modelText, field, field + "    public var measuredNote: String?\n") }
    var incompatible: () throws -> Void { save(model, modelText, field, field + "    public var measuredRevision: Int = 0\n") }

    var original: () throws -> Void {
        {
            try save(screens, screensText, label, label)()
            try save(model, modelText, field, field)()
        }
    }

    func restore() { try? original() }
}


/// The copies `measure` keeps in the user's cache, `<tag>/<name>`, one per
/// project root, so a project measured again builds incrementally. Each
/// `<tag>/.tide-measure-source` names the root it copies, and its time is the copy's last
/// use. Bounded: each run removes every other copy whose project is gone,
/// unused for `unused`, or past the newest `limit`; a copy that names no
/// project (made before copies named theirs) goes once unused for `legacy`.
enum MeasureCache {
    static let limit = 16
    static let unused: TimeInterval = 7 * 24 * 3600
    static let legacy: TimeInterval = 3600

    /// `entry` named as the copy of `source`, used at `now`. The name is
    /// replaced whole: another run's `evict` reading one half written would
    /// find no such project and remove the copy in use.
    static func record(_ entry: URL, source: String, now: Date = Date()) throws {
        let file = entry.appendingPathComponent(".tide-measure-source")
        try Data(source.utf8).write(to: file, options: .atomic)
        try FileManager.default.setAttributes([.modificationDate: now], ofItemAtPath: file.path)
    }

    /// Removes the copies in `directory` past the bound, never `keep`'s.
    static func evict(_ directory: URL, keeping keep: String, now: Date = Date()) {
        let files = FileManager.default
        guard let tags = try? files.contentsOfDirectory(atPath: directory.path) else { return }
        func modified(_ path: String) -> Date? { (try? files.attributesOfItem(atPath: path))?[.modificationDate] as? Date }
        var kept: [(tag: String, used: Date)] = []
        for tag in tags where tag != keep {
            let entry = directory.appendingPathComponent(tag)
            let file = entry.appendingPathComponent(".tide-measure-source")
            let source = try? String(contentsOf: file, encoding: .utf8)
            let used = modified(source == nil ? entry.path : file.path) ?? .distantPast
            let gone = source.map { !files.fileExists(atPath: $0) || now.timeIntervalSince(used) > unused }
                ?? (now.timeIntervalSince(used) > legacy)
            if gone { try? files.removeItem(at: entry) } else { kept.append((tag, used)) }
        }
        for old in kept.sorted(by: { $0.used > $1.used }).dropFirst(limit - 1) {
            try? files.removeItem(at: directory.appendingPathComponent(old.tag))
        }
    }
}
#endif
