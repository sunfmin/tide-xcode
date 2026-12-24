#if os(macOS)
import Foundation
import TideScene
import XCTest

@testable import TideHost

/// The host's contract with tide-xcode's MoonBit side, held in step by
/// fixtures rather than a generator (docs/adr/0007-native-host.md,
/// Boundary): one sample of each command and of each thing the host writes,
/// encoded from these types into fixtures/wire/, which tide-xcode's
/// `hostwire` package decodes and encodes back. A field added, removed or
/// renamed here changes a sample, and this test fails until the fixture is
/// written again (`TIDE_WIRE_WRITE=1 swift test --filter WireFixtureTests`)
/// and hostwire reads it.
final class WireFixtureTests: XCTestCase {
    static let directory = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        .deletingLastPathComponent().appendingPathComponent("fixtures/wire")

    /// Every command the host answers has its fixture, and each fixture
    /// is the command as these types encode it.
    func testEveryCommandHasItsFixture() throws {
        for name in HostCommand.Name.allCases {
            try check("command-\(name.rawValue).json", Samples.command(name))
        }
    }

    /// Every reply field, the files `captures`, `replay`, `measure` and
    /// `screenshots` write, the plan `screenshots` reads, and the catalog.
    func testEveryOutputHasItsFixture() throws {
        try check("reply.json", Samples.reply)
        try check("catalog.json", Samples.catalog)
        try check("captures.json", Stamped(Samples.manifest, by: Samples.hostBuild))
        try check("replay.json", Stamped(Samples.replay, by: Samples.hostBuild))
        try check("measurement.json", Stamped(Samples.measurement, by: Samples.hostBuild))
        try check("screenshots.json", Stamped(Samples.taken, by: Samples.hostBuild))
        try check("screenshots-plan.json", Samples.plan)
        try check("module-fault.json", ModuleFault(library: 1, host: 2...3))
        try check("mark.json", Mark(.lease, of: "iPhone", drawn: 3, total: 120, crash: "scenario detail, variant mac, Mac: crashed the macOS host", at: 1.5))
    }

    /// No fixture is left that no sample writes: a command removed here is
    /// removed from hostwire's too.
    func testNoFixtureIsStale() throws {
        let written = Set(HostCommand.Name.allCases.map { "command-\($0.rawValue).json" } + [
            "reply.json", "catalog.json", "captures.json", "replay.json", "measurement.json",
            "screenshots.json", "screenshots-plan.json", "module-fault.json", "mark.json",
        ])
        let found = Set(try FileManager.default.contentsOfDirectory(atPath: Self.directory.path).filter { $0.hasSuffix(".json") })
        XCTAssertEqual(found.subtracting(written).sorted(), [], "fixtures no sample writes")
    }

    func check<T: Encodable>(_ name: String, _ value: T) throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        let encoded = try encoder.encode(value) + Data("\n".utf8)
        let file = Self.directory.appendingPathComponent(name)
        if ProcessInfo.processInfo.environment["TIDE_WIRE_WRITE"] == "1" {
            try FileManager.default.createDirectory(at: Self.directory, withIntermediateDirectories: true)
            try encoded.write(to: file)
            return
        }
        guard let fixture = try? Data(contentsOf: file) else {
            return XCTFail("fixtures/wire/\(name) is missing: write it with `TIDE_WIRE_WRITE=1 swift test --filter WireFixtureTests` in runtime/, then have hostwire read it")
        }
        XCTAssertEqual(
            String(decoding: fixture, as: UTF8.self), String(decoding: encoded, as: UTF8.self),
            "fixtures/wire/\(name) is not what Wire.swift encodes: write it again (`TIDE_WIRE_WRITE=1 swift test --filter WireFixtureTests`) and bring hostwire to it"
        )
    }
}

/// One sample of each, every optional field set, so that every field is in
/// a fixture.
enum Samples {
    static let hostBuild = HostBuild(tool: "tide-xcode/0.1.0", digest: "3f9a0c1d")
    static let variant = Variant("iphone-dark-xxl", platform: "iPhone", width: 393, height: 852, dark: true, textSize: "xxxLarge", locale: "ja_JP")
    static let items = [SemanticItem("add", role: "button", label: "Add"), SemanticItem("task-1", role: "row", label: "Buy milk")]
    static let presentation = Presentation(focus: "title", scroll: "task-1")
    static let run = JSONValue.object(["state": .object(["draft": .string("milk")]), "world": .object(["now": .number(1500)])])
    static let runtime = HostRuntime(pid: 4242, system: "iOS 27.2", model: "Mac16,10", iOSAppOnMac: true, idiom: "pad",
                                     screenScale: 2, screenWidth: 820, screenHeight: 1180, textScales: false)
    static let expect: [Expectation] = [.screen("list"), .items(role: "row", ids: ["task-1"]), .shows("add"), .hides("error")]

    static func command(_ name: HostCommand.Name) -> HostCommand {
        var c = HostCommand(name)
        c.id = 7
        c.session = "a"
        switch name {
        case .open:
            c.scenario = "list-empty"
            c.finished = true
            c.variant = "iphone-light"
            c.restore = run
            c.store = variant
        case .scenario:
            c.scenario = "list-two"
            c.finished = false
        case .send: c.action = .object(["add": .object(["title": .string("Buy milk")])])
        case .advance: c.milliseconds = 250
        case .focus, .scroll: c.target = "task-1"
        case .variant: c.store = variant
        case .capture:
            c.path = "/tmp/frame.png"
            c.scale = 3
        case .inspect, .close, .controls: break
        case .reload, .catalog: c.session = nil
        case .press, .clear:
            c.target = "add"
            c.index = 1
        case .type:
            c.target = "title"
            c.index = 0
            c.text = "Buy milk\u{E007}"
        case .wheel:
            c.x = 120.5
            c.y = 300
            c.dx = 0
            c.dy = -40
        case .shot:
            c.target = "add"
            c.index = 0
            c.scale = 1
        }
        return c
    }

    static let steps: [JSONValue] = [
        .object(["send": .object(["_0": .object(["open": .object(["id": .string("task-1")])])])]),
        .object(["advance": .object(["_0": .number(300)])]),
    ]
    /// A catalog as a library's exports encode it: TideScene gives it no
    /// public initializer but its decoder.
    static let catalog: Catalog = try! JSONValue.object([
        "abi": .number(Double(Catalog.abi)), "prototype": .string("Tasks"),
        "screens": .array([.string("list"), .string("detail")]),
        "variants": try! JSONValue(encoding: [variant]),
        "scenarios": .array([.object([
            "id": .string("list-two"), "title": .string("Two tasks"), "screen": .string("list"), "ends": .string("detail"),
            "steps": .array(steps), "expect": try! JSONValue(encoding: expect),
            "failures": .array([.string("screen is list, not detail")]), "scroll": .string("task-1"),
        ])]),
    ]).decode(Catalog.self)

    static let capture = Capture(
        path: "list-two/iphone-dark-xxl.png", sha256: "9f86d081884c7d659a2feaa0c55ad015a3bf4f1b2b0b822cd15d6c15b0f00a08",
        width: 786, height: 1704, scale: 2, session: "capture-list-two-iphone-dark-xxl", scenario: "list-two", screen: "list",
        variant: "iphone-dark-xxl", platform: "iPhone", rightToLeft: false, host: "iOS", presentation: presentation, revision: "r1",
        semantics: items,
        elements: [
            Element(id: "navigation-bar", role: "toolbar", label: nil, text: nil, prompt: nil, value: nil, frame: [0, 0, 393, 96], enabled: true,
                    prominent: false, heading: false, selected: false, part: false, multiline: false, truncated: false, hit: nil, background: nil),
            Element(id: "add", role: "button", label: "Add", text: nil, prompt: nil, value: nil, frame: [16, 40, 88, 44], enabled: true,
                    prominent: true, heading: false, selected: false, part: false, multiline: false, truncated: false, hit: [0, 40, 393, 44], symbol: [54, 55, 13, 14], background: "#0A5FCC",
                    points: 17, largest: 28, weight: "semibold", foreground: "#FFFFFF"),
            Element(id: "container", role: "container", label: nil, text: nil, prompt: nil, value: nil, frame: [0, 0, 393, 852], enabled: true,
                    prominent: false, heading: false, selected: false, part: false, multiline: false, truncated: false, hit: nil, background: "#F2F2F7"),
        ],
        approximations: ["text drawn at the Mac's text size"], runtime: runtime, undrawn: ["an alert"],
        beyond: Beyond([.init(shown: .zero, above: 0, below: 10, right: 2400), .init(shown: .zero, above: 12.4, below: 640)]), mapless: true,
        sideways: [[0, 600, 393, 152]], barCleared: false, barFoot: 52, roleless: ["thread.valley"], past: ["task-9"]
    )
    static let uncovered = Uncovered(variant: "mac-light", platform: "Mac", reason: "only a macOS host renders macOS")

    static var reply: HostReply {
        var r = HostReply(
            error: "no session b",
            session: SessionSummary(id: "a", prototype: "Tasks", scenario: "list-two", screen: "list", variant: "iphone-light",
                                    presentation: presentation, semantics: items, run: run),
            capture: capture,
            reload: ReloadReport(revision: "r2", buildSeconds: 1.5, loadMs: 12.25,
                                 sessions: [.init(session: "a", kept: true), .init(session: "b", kept: false, reset: "the state no longer decodes")],
                                 error: "build failed"),
            catalog: catalog
        )
        r.id = 7
        r.refusal = .notInteractable
        r.catalogs = [catalog]
        r.revision = "r1"
        r.controls = [Control(id: "add", role: "button", label: "Add", value: "on", traits: ["button", "selected"], rect: Rect(x: 16, y: 40, width: 88, height: 44))]
        r.bounds = Rect(x: 0, y: 0, width: 393, height: 852)
        r.textSize = "xxxLarge"
        r.approximations = ["no Dynamic Type on the Mac"]
        r.changed = ["task-1"]
        r.actions = [.object(["add": .object(["title": .string("Buy milk")])])]
        r.uncovered = [uncovered]
        r.runtime = runtime
        r.png = "iVBORw0KGgo="
        r.ms = 3.5
        return r
    }

    static let manifest = Captures.Manifest(prototype: "Tasks", revision: "r1", host: "iOS", captures: [capture],
                                            uncovered: [uncovered], failing: ["list-two": ["screen is list, not detail"]],
                                            crashed: ["add-sheet": "the iOS host's app has ended in `open`, of session capture-add-sheet-iphone-light, scenario add-sheet, variant iphone-light: EXC_BAD_ACCESS (SIGSEGV); report: /Users/me/Library/Logs/DiagnosticReports/tide-ios-host-2026-12-14-050000.ips"])

    static let replay = Replay.Record(prototype: "Tasks", revision: "r1", host: "iOS", scenarios: [
        Replay.Scenario(id: "list-two", title: "Two tasks", screen: "list", ends: "detail", expect: expect,
                        failures: ["screen is list, not detail"], run: run, elements: items),
    ])

    static let stats = Measure.Stats([12.5, 20, 31.25], failures: 1)
    static let measurement = Measure.Report(
        platform: .iOS, runtime: runtime, machine: "Mac16,10", os: "Version 27.2", workspace: "/tmp/measure",
        firstBuildSeconds: 41.5, coldStart: stats, switchScreen: stats, switchState: stats, png: stats, editToVisible: stats,
        edits: [Measure.Edit(edit: "view 1: the Add button's label", ms: 1800.5, buildSeconds: 1.25, visible: true,
                             sessions: [.init(session: "a", kept: true)], error: "no reload within 120s")],
        budget: Measure.budget, met: ["png": true, "switch_screen": false],
        over: ["switch_screen: p95 120.5 ms of 3 samples, 1 failed, over 100 ms"], notes: ["no remote transport is measured here (ADR 0004)"]
    )

    static let taken = Screenshots.Taken(prototype: "Tasks", revision: "r1", unknown: ["gone"], declared: ["list-two"],
                                         captures: [capture], uncovered: [.init(path: "mac/1.png", reason: "only a macOS host renders macOS")],
                                         failing: ["list-two": ["screen is list, not detail"]])

    static let plan = Screenshots.Plan(shots: [.init(path: "/tmp/stage/iphone/1.png", scenario: "list-two", variant: variant, scale: 3)])
}
#endif
