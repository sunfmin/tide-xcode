import AppKit
import Charts
import Foundation
import CoreImage
import ImageIO
import SwiftUI
import TideScene
import XCTest

@testable import TideHost

/// A prototype of one screen, linked into the test: a spinner in a split
/// view's detail, under the tint an app gives its root.
private enum Waiting: Prototype {
    struct State: Codable, Equatable {}
    enum Action: Codable, Equatable { case none }
    struct Fixtures: Codable, Equatable {}
    static let name = "Waiting"
    static let scenarios = [Scenario<Waiting>("waiting", "Waiting", state: State(), fixtures: Fixtures())]
    static let variants = [false, true].map { Variant($0 ? "dark" : "light", platform: "Mac", width: 800, height: 600, dark: $0) }
    static func screen(of state: State) -> String { "waiting" }
    static func semantics(of state: State) -> [SemanticItem] { [] }
    static func reduce(_ state: inout State, _ action: Action, _ world: inout World<Action, Fixtures>) {}
    static func view(_ state: State, send: @escaping (Action) -> Void) -> some View {
        NavigationSplitView { Text("Side") } detail: { ProgressView() }.tint(.red)
    }
}

/// A prototype of one screen, linked into the test: a plan under a heading,
/// its bed placed far down it by `.position`, in a `ScrollView` that follows
/// its scenario's scroll target or not.
private enum Plan: Prototype {
    struct State: Codable, Equatable { var follows: Bool }
    enum Action: Codable, Equatable { case none }
    struct Fixtures: Codable, Equatable {}
    static let name = "Plan"
    static let scenarios = [
        Scenario<Plan>("followed", "Followed", state: State(follows: true), fixtures: Fixtures(), scroll: "bed-deep"),
        Scenario<Plan>("unfollowed", "Not followed", state: State(follows: false), fixtures: Fixtures(), scroll: "bed-deep"),
    ]
    static let variants = [Variant("mac", platform: "Mac", width: 800, height: 600)]
    static func screen(of state: State) -> String { "plan" }
    static func semantics(of state: State) -> [SemanticItem] { [SemanticItem("bed-deep", role: "button", label: "Deep bed")] }
    static func reduce(_ state: inout State, _ action: Action, _ world: inout World<Action, Fixtures>) {}
    static func view(_ state: State, send: @escaping (Action) -> Void) -> some View {
        ScrollViewReader { proxy in
            let plan = ScrollView {
                Text("Plan").frame(height: 200)
                ZStack { Button("Deep bed") {}.semantic("bed-deep").position(x: 200, y: 1800) }.frame(height: 2000)
            }
            if state.follows { plan.scrolls(proxy) } else { plan }
        }
    }
}

/// A prototype of one screen, linked into the test: a black block of words'
/// size that slides 200 pt down in 0.3 s once it has appeared, or beside one
/// at rest a mark that turns without end.
private enum Moving: Prototype {
    struct State: Codable, Equatable { var rests: Bool }
    enum Action: Codable, Equatable { case none }
    struct Fixtures: Codable, Equatable {}
    static let name = "Moving"
    static let scenarios = [
        Scenario<Moving>("arriving", "Arriving", state: State(rests: true), fixtures: Fixtures()),
        Scenario<Moving>("turning", "Turning", state: State(rests: false), fixtures: Fixtures()),
    ]
    static let variants = [Variant("mac", platform: "Mac", width: 400, height: 400)]
    static func screen(of state: State) -> String { "moving" }
    static func semantics(of state: State) -> [SemanticItem] { [] }
    static func reduce(_ state: inout State, _ action: Action, _ world: inout World<Action, Fixtures>) {}
    static func view(_ state: State, send: @escaping (Action) -> Void) -> some View { Screen(rests: state.rests) }

    struct Screen: View {
        let rests: Bool
        @State private var appeared: Date?
        var body: some View {
            TimelineView(.animation) { time in
                let since = appeared.map { time.date.timeIntervalSince($0) } ?? 0
                VStack(spacing: 0) {
                    Color.white.frame(height: rests ? 200 * min(max(since / 0.3, 0), 1) : 0)
                    Text("Words").foregroundStyle(.black).frame(width: 100, height: 40).background(.black, ignoresSafeAreaEdges: []).accessibilityIdentifier("words")
                    if !rests { Color.red.frame(width: 20, height: 40).rotationEffect(.degrees(since * 360)).frame(height: 60) }
                    Spacer(minLength: 0)
                }
            }
            .frame(width: 400, height: 400).background(.white)
            .onAppear { appeared = Date() }
        }
    }
}

/// The host on the reference prototype, Examples/Tasks, built once for the
/// whole case. Every program the host starts runs with a stand-in `xcrun`
/// and `simctl` first on PATH, which record any use of a simulator.
@MainActor
final class HostTests: XCTestCase {
    static let package = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        .appendingPathComponent("Examples/Tasks")
    static var shared: SceneHost?
    /// The stand-ins and what they record: named as no other process's can
    /// have been (a pid comes back), and removed as this one ends.
    static let standins = FileManager.default.temporaryDirectory.appendingPathComponent("tide-host-standins-\(UUID().uuidString)")
    static var simulatorLog: URL { standins.appendingPathComponent("simulator.log") }

    var host: SceneHost { HostTests.shared! }
    var out: URL!

    override func setUp() async throws {
        if HostTests.shared == nil {
            try HostTests.installStandins()
            HostTests.shared = try SceneHost(Builder(package: HostTests.package, product: "TasksScenes"),
                                        scratch: HostTests.standins.appendingPathComponent("loads"))
        }
        out = FileManager.default.temporaryDirectory.appendingPathComponent("tide-host-test-\(UUID().uuidString)")
    }

    override func tearDown() async throws {
        for id in host.sessionIDs { _ = host.handle(HostCommand(.close, session: id)) }
        try? FileManager.default.removeItem(at: out)
    }

    /// `xcrun` passes through, but records and refuses `simctl`; `simctl`
    /// records and fails.
    static func installStandins() throws {
        atexit { try? FileManager.default.removeItem(at: HostTests.standins) }
        try FileManager.default.createDirectory(at: standins, withIntermediateDirectories: true)
        let log = simulatorLog.path
        let scripts = [
            "xcrun": "#!/bin/sh\nfor a in \"$@\"; do case \"$a\" in *simctl*|*simulator*) echo \"xcrun $*\" >> '\(log)'; exit 1;; esac; done\nexec /usr/bin/xcrun \"$@\"\n",
            "simctl": "#!/bin/sh\necho \"simctl $*\" >> '\(log)'\nexit 1\n",
        ]
        for (name, body) in scripts {
            let path = standins.appendingPathComponent(name)
            try body.write(to: path, atomically: true, encoding: .utf8)
            try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: path.path)
        }
        setenv("PATH", "\(standins.path):\(ProcessInfo.processInfo.environment["PATH"] ?? "/usr/bin:/bin")", 1)
    }

    @discardableResult
    func ok(_ command: HostCommand, file: StaticString = #filePath, line: UInt = #line) -> HostReply {
        let reply = host.handle(command)
        XCTAssertNil(reply.error, "\(command.command): \(reply.error ?? "")", file: file, line: line)
        return reply
    }

    func capture(_ session: String, _ name: String) -> Capture {
        ok(HostCommand(.capture, session: session, path: out.appendingPathComponent("\(name).png").path)).capture!
    }

    func testTwoSessionsKeepTheirOwnNavigationFocusAndWindow() {
        ok(HostCommand(.open, session: "a", scenario: "list-loaded"))
        ok(HostCommand(.open, session: "b", scenario: "list-loaded", variant: "mac-dark"))
        let before = capture("b", "b-before")
        XCTAssertEqual(capture("b", "b-again").sha256, before.sha256, "unchanged")

        ok(HostCommand(.send, session: "a", action: .object(["open": .object(["id": .string("task-report")])])))
        ok(HostCommand(.focus, session: "b", target: "tasks.draft"))
        let a = ok(HostCommand(.inspect, session: "a")).session!
        let b = ok(HostCommand(.inspect, session: "b")).session!
        XCTAssertEqual(a.screen, "detail")
        XCTAssertEqual(a.presentation, Presentation())
        XCTAssertEqual(b.screen, "list")
        XCTAssertEqual(b.presentation, Presentation(focus: "tasks.draft"))
        XCTAssertNotEqual(capture("a", "a").sha256, before.sha256)
        XCTAssertEqual([capture("a", "a").width, capture("b", "b").width], [2048, 2048])

        ok(HostCommand(.close, session: "a"))
        XCTAssertEqual(host.sessionIDs, ["b"])
        XCTAssertEqual(host.handle(HostCommand(.inspect, session: "a")).error, "no session a; open ones are b")
        ok(HostCommand(.focus, session: "b", target: nil))
        XCTAssertEqual(capture("b", "b-after").sha256, before.sha256)
    }

    func testAStateSwitchShowsTheScenariosItemsByTheirIDs() {
        ok(HostCommand(.open, session: "a", scenario: "list-loading"))
        XCTAssertEqual(ok(HostCommand(.advance, session: "a", milliseconds: 0)).session!.semantics.map(\.id), ["tasks.title", "tasks.loading"])
        let empty = ok(HostCommand(.scenario, session: "a", scenario: "list-empty")).session!
        XCTAssertTrue(empty.semantics.contains { $0.id == "tasks.empty" })
        let recovered = ok(HostCommand(.scenario, session: "a", scenario: "recovered", finished: true)).session!
        XCTAssertEqual(recovered.semantics.filter { $0.role == "row" }.map(\.id), ["task-groceries", "task-dentist", "task-report"])
        let scrolled = capture("a", "top")
        ok(HostCommand(.scenario, session: "a", scenario: "list-long"))
        let top = capture("a", "long-top")
        ok(HostCommand(.scroll, session: "a", target: "task-30"))
        XCTAssertNotEqual(capture("a", "long-scrolled").sha256, top.sha256)
        XCTAssertNotEqual(scrolled.sha256, top.sha256)
    }

    func testTheCaptureIsBoundToItsEvidence() throws {
        ok(HostCommand(.open, session: "a", scenario: "detail", variant: "mac-dark"))
        let capture = capture("a", "detail")
        XCTAssertEqual(capture.screen, "detail")
        XCTAssertEqual(capture.variant, "mac-dark")
        XCTAssertEqual([capture.platform, capture.host], ["Mac", "macOS"])
        XCTAssertEqual(capture.revision, try SceneHost.digest(HostTests.package))
        XCTAssertEqual(capture.approximations, Canvas.approximations(of: try XCTUnwrap(Variant.standard.first { $0.id == "mac-dark" })))
        let png = try Data(contentsOf: URL(fileURLWithPath: capture.path))
        XCTAssertEqual(Array(png.prefix(4)), [0x89, 0x50, 0x4E, 0x47])
    }

    func testAScreenshotIsItsVariantsPointsTimesItsScaleOpaqueAndAnUndeclaredScenarioDrawsNothing() throws {
        let mac = Variant("mac", platform: "Mac", width: 1440, height: 900, locale: "en")
        let iphone = Variant("iphone", platform: "iPhone", width: 393, height: 852, locale: "en")
        let path = out.appendingPathComponent("shot.png").path
        let phone = out.appendingPathComponent("phone.png").path
        let taken = try Screenshots.take(host, .init(shots: [
            .init(path: path, scenario: "detail", variant: mac, scale: 2),
            .init(path: phone, scenario: "detail", variant: iphone, scale: 3),
        ]))
        XCTAssertEqual(taken.unknown, [])
        XCTAssertEqual(taken.captures.map { [$0.width, $0.height, $0.scale] }, [[2880, 1800, 2]])
        XCTAssertEqual(taken.uncovered.map(\.path), [phone], "the iPhone shot is reported, never drawn by AppKit")
        XCTAssertFalse(FileManager.default.fileExists(atPath: phone))
        let png = try Data(contentsOf: URL(fileURLWithPath: path))
        // IHDR: width and height big-endian at 16 and 20, the colour type at
        // 25: 2 is RGB, no alpha.
        XCTAssertEqual(png[25], 2)
        XCTAssertEqual(host.sessionIDs, [])

        let other = out.appendingPathComponent("never.png").path
        let refused = try Screenshots.take(host, .init(shots: [
            .init(path: other, scenario: "detail", variant: mac, scale: 2),
            .init(path: other, scenario: "nope", variant: mac, scale: 2),
        ]))
        XCTAssertEqual(refused.unknown, ["nope"])
        XCTAssertTrue(refused.declared.contains("detail"))
        XCTAssertEqual(refused.captures, [])
        XCTAssertFalse(FileManager.default.fileExists(atPath: other))
    }

    /// A Mac capture draws its window as the active one, as a user sees
    /// it: a `.borderedProminent` button is filled with its tint and its
    /// label is white, never the white button and dark label of a window
    /// in the background.
    func testAMacCaptureDrawsTheWindowActiveWithAProminentButtonTinted() throws {
        // `tide-host` itself, as tide-xcode runs it: this test's own process
        // draws its windows active whatever the host does.
        let binary = Bundle(for: HostTests.self).bundleURL.deletingLastPathComponent().appendingPathComponent("tide-host")
        let png = out.appendingPathComponent("failure.png").path
        let commands = [
            HostCommand(.open, session: "a", scenario: "list-failure", variant: "mac-light"),
            HostCommand(.controls, session: "a"),
            HostCommand(.capture, session: "a", path: png),
        ]
        let input = commands.map { String(decoding: try! JSONEncoder().encode($0), as: UTF8.self) }.joined(separator: "\n") + "\n"
        let process = Process()
        process.executableURL = binary
        process.arguments = ["serve", "--package", HostTests.package.path, "--product", "TasksScenes"]
        let (stdin, stdout) = (Pipe(), Pipe())
        (process.standardInput, process.standardOutput) = (stdin, stdout)
        try process.run()
        stdin.fileHandleForWriting.write(Data(input.utf8))
        try stdin.fileHandleForWriting.close()
        let said = String(decoding: stdout.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
        process.waitUntilExit()
        let replies = said.split(separator: "\n").compactMap { try? JSONDecoder().decode(HostReply.self, from: Data($0.utf8)) }
        XCTAssertNil(replies.first { $0.error != nil }?.error, said)
        let button = try XCTUnwrap(replies.compactMap(\.controls).first?.first { $0.id == "tasks.retry" }?.rect, said)
        let pixels = try Pixels(png)
        let inside = pixels.within(x: Double(button.x) + 3, y: Double(button.y) + 3, width: Double(button.width) - 6, height: Double(button.height) - 6)
        XCTAssertFalse(inside.isEmpty, "\(button)")
        let tinted = inside.filter { $0.blue - $0.red > 0.4 }.count
        XCTAssertGreaterThan(Double(tinted) / Double(max(1, inside.count)), 0.5, "the button is filled with its tint: \(button)")
        XCTAssertTrue(inside.contains { min($0.red, $0.green, $0.blue) > 0.9 }, "its label is white")
        XCTAssertFalse(inside.contains { max($0.red, $0.green, $0.blue) < 0.35 }, "no dark label")
    }

    /// `build` answers what `serve` will show and on what runtime, then ends;
    /// neither it nor a `serve` whose input ended leaves its directory.
    func testBuildNamesWhatServeShowsAndNeitherLeavesItsDirectoryBehind() throws {
        let binary = Bundle(for: HostTests.self).bundleURL.deletingLastPathComponent().appendingPathComponent("tide-host")
        for verb in ["build", "serve"] {
            let process = Process()
            process.executableURL = binary
            process.arguments = [verb, "--package", HostTests.package.path, "--product", "TasksScenes"]
            let stdout = Pipe()
            (process.standardInput, process.standardOutput) = (FileHandle.nullDevice, stdout)
            try process.run()
            let said = stdout.fileHandleForReading.readDataToEndOfFile()
            process.waitUntilExit()
            let reply = try JSONDecoder().decode(HostReply.self, from: said)
            XCTAssertEqual(reply.catalog?.prototype, "Tasks")
            XCTAssertEqual(reply.runtime?.system, HostRuntime.current.system)
            if verb == "build" { XCTAssertEqual(reply.catalogs?.map(\.prototype), host.catalogs.map(\.prototype)) }
            let scratch = FileManager.default.temporaryDirectory.appendingPathComponent("tide-host-\(process.processIdentifier)")
            XCTAssertFalse(FileManager.default.fileExists(atPath: scratch.path), "\(verb) left \(scratch.path)")
        }
    }

    /// `captures --variants`: the variants given are drawn in place of the
    /// catalog's, those of this host's platform alone, the rest named
    /// uncovered (tide-xcode's `evidence` gives the design system's).
    func testCapturesDrawTheVariantsGivenInPlaceOfTheCatalogs() throws {
        let given = [
            Variant("mac-dark-zh-Hans", platform: "Mac", width: 1440, height: 900, dark: true, locale: "zh-Hans"),
            Variant("iphone-light-en-accessibility3", platform: "iPhone", width: 393, height: 852, textSize: "accessibility3", locale: "en"),
        ]
        let manifest = try Captures.write(host, to: out, variants: given)
        XCTAssertEqual(Set(manifest.captures.map(\.variant)), ["mac-dark-zh-Hans"])
        XCTAssertEqual(manifest.captures.count, host.catalog.scenarios.count)
        XCTAssertTrue(manifest.captures.allSatisfy { $0.width == 2880 })
        XCTAssertEqual(manifest.uncovered.map(\.variant), ["iphone-light-en-accessibility3"])
        XCTAssertEqual(host.sessionIDs, [])
    }

    /// A Mac capture is drawn with focus where a window shown on screen
    /// puts it, as a user sees it: a sidebar's selected row is the accent's
    /// fill, the list holding focus, never the grey of a list without it.
    func testAMacCaptureDrawsTheSidebarsSelectedRowInTheAccentAsTheShownWindowFocusesTheList() throws {
        let canvas = Canvas(Variant("mac", platform: "Mac", width: 1024, height: 772), whole: false)
        defer { canvas.close() }
        canvas.place(NSHostingView(rootView: NavigationSplitView {
            List(selection: .constant("a")) {
                Text("First").tag("a")
                Text("Second").tag("b")
            }
        } detail: {
            Text("First")
        }))
        let table = try XCTUnwrap(canvas.window.firstResponder as? NSTableView, "focus: \(String(describing: canvas.window.firstResponder))")
        // The row as its row view draws it: the window's whole frame leaves
        // out a floating sidebar's content, drawn by the window server.
        let row = try XCTUnwrap(table.rowView(atRow: 0, makeIfNecessary: false))
        let image = try XCTUnwrap(row.bitmapImageRepForCachingDisplay(in: row.bounds))
        row.cacheDisplay(in: row.bounds, to: image)
        let fills = (0..<image.pixelsWide).compactMap { image.colorAt(x: $0, y: image.pixelsHigh / 2)?.usingColorSpace(.sRGB) }
        XCTAssertTrue(fills.contains { $0.alphaComponent > 0.9 && $0.blueComponent - $0.redComponent > 0.3 },
                      "the selected row draws no accent: \(Set(fills.map { "\($0.redComponent) \($0.greenComponent) \($0.blueComponent) \($0.alphaComponent)" }))")
    }

    /// A color set's `Contents.json` of `entries`, as Xcode writes it.
    private func colorSet(_ entries: [String]) -> Data {
        Data("{\"colors\": [\(entries.joined(separator: ","))], \"info\": {\"author\": \"xcode\", \"version\": 1}}".utf8)
    }

    /// A package that holds only the color set of its accent.
    private func accented(_ entries: String...) throws -> URL {
        let package = out.appendingPathComponent("accented-\(UUID().uuidString)")
        let set = package.appendingPathComponent("App/Assets.xcassets/AccentColor.colorset")
        try FileManager.default.createDirectory(at: set, withIntermediateDirectories: true)
        try colorSet(entries).write(to: set.appendingPathComponent("Contents.json"))
        return package
    }

    private func entry(_ red: String, _ green: String, _ blue: String, space: String = "srgb", idiom: String = "universal", dark: Bool = false) -> String {
        """
        {"color": {"color-space": "\(space)", "components": {"alpha": "1.000", "red": "\(red)", "green": "\(green)", "blue": "\(blue)"}}, "idiom": "\(idiom)"\(dark ? ", \"appearances\": [{\"appearance\": \"luminosity\", \"value\": \"dark\"}]" : "")}
        """
    }

    /// What AppKit tints by itself is in the accent of the project a host
    /// loads, as in its app, light and dark: the selected row of a sidebar,
    /// whatever its list's tint, and a default button. A project that
    /// declares none keeps the system's blue.
    func testAMacCaptureDrawsWhatAppKitTintsInTheProjectsAccent() throws {
        let library = try Builder(package: HostTests.package, product: "TasksScenes").build().library
        func load(_ package: URL) throws {
            _ = try SceneHost(Builder(package: package, product: "TasksScenes"), scratch: out.appendingPathComponent(UUID().uuidString), built: (library, "r"))
        }
        defer { AppAccent.use(HostTests.package) }
        let green = try accented(entry("0x2B", "0x61", "0x40"), entry("0x3A", "0x80", "0x55", dark: true))
        for (package, light, dark) in [(green, [0x2B, 0x61, 0x40], [0x3A, 0x80, 0x55]), (HostTests.package, [0x00, 0x7A, 0xFF], [0x00, 0x7A, 0xFF])] {
            try load(package)
            XCTAssertEqual(AppAccent.approximations, [])
            for (isDark, accent) in [(false, light), (true, dark)] {
                let canvas = Canvas(Variant("mac", platform: "Mac", width: 800, height: 600, dark: isDark), whole: false)
                defer { canvas.close() }
                canvas.place(NSHostingView(rootView: NavigationSplitView {
                    List(selection: .constant("a")) {
                        Text("First").accessibilityIdentifier("row").tag("a")
                        Text("Second").tag("b")
                    }.tint(.red)
                } detail: {
                    Button("Save it all now") {}.keyboardShortcut(.defaultAction).accessibilityIdentifier("save")
                }.frame(width: 800, height: 600)))
                let found = canvas.found()
                let path = out.appendingPathComponent("accent-\(UUID().uuidString).png")
                try Session.write(try canvas.png(opaque: true).png, to: path)
                let pixels = try Pixels(path.path)
                for id in ["row", "save"] {
                    let frame = try XCTUnwrap(found.first { $0.id == id }, "\(found)").frame
                    // Beside the row's text, and inside the button's edge.
                    let at = id == "row" ? CGPoint(x: frame.maxX + 8, y: frame.midY) : CGPoint(x: frame.minX + 6, y: frame.midY)
                    let drawn = try XCTUnwrap(pixels.within(x: at.x, y: at.y, width: 1, height: 1).first)
                    let channels = [drawn.red, drawn.green, drawn.blue].map { Int(($0 * 255).rounded()) }
                    XCTAssertTrue(zip(channels, accent).allSatisfy { abs($0 - $1) <= 12 }, "\(id), dark \(isDark): \(channels), not the accent \(accent)")
                }
            }
        }
    }

    /// The accent is read as the asset catalog resolves it on a Mac
    /// (measured with `actool` on macOS 27.2), in each form Xcode writes a
    /// channel. A color the host does not read is told, never passed for
    /// the app's.
    func testTheProjectsAccentIsReadAsItsAssetCatalogResolvesIt() throws {
        func read(_ entries: String...) -> [String]? {
            guard let color = AppAccent.color(colorSet(entries)) else { return nil }
            return [NSAppearance.Name.aqua, .darkAqua].map { name in
                var said = ""
                NSAppearance(named: name)!.performAsCurrentDrawingAppearance {
                    let c = color.usingColorSpace(.sRGB)!
                    said = [c.redComponent, c.greenComponent, c.blueComponent].map { String(format: "%02X", Int(($0 * 255).rounded())) }.joined()
                }
                return said
            }
        }
        let universal = [entry("0x2B", "0x61", "0x40"), entry("0x86", "0xCF", "0x9C", dark: true)]
        XCTAssertEqual(read(universal[0]), ["2B6140", "2B6140"])
        XCTAssertEqual(read(universal[0], universal[1]), ["2B6140", "86CF9C"])
        XCTAssertEqual(read(universal[0], universal[1], entry("17", "34", "51", idiom: "mac")), ["112233", "86CF9C"])
        XCTAssertEqual(read(universal[0], universal[1], entry("17", "34", "51", idiom: "mac"), entry("0.2", "0.4", "0.6", idiom: "mac", dark: true)), ["112233", "336699"])
        XCTAssertEqual(read(entry("1.000", "1.000", "1.000", space: "display-p3")), ["FFFFFF", "FFFFFF"])
        XCTAssertNil(read(entry("1.000", "1.000", "1.000", space: "gray-gamma-22")))
        XCTAssertNil(read("{\"idiom\": \"universal\"}"))

        defer { AppAccent.use(HostTests.package) }
        AppAccent.use(try accented("{\"idiom\": \"universal\"}"))
        let told = Canvas.approximations(of: Variant("mac", platform: "Mac", width: 800, height: 600)).filter { $0.contains("accent, such as a sidebar's selected row") }
        XCTAssertEqual(told.count, 1)
    }

    /// A Mac capture draws a `.borderedProminent` toolbar button filled with
    /// the accent, as a focused window on screen does (measured with
    /// `screencapture -l` of a key window on macOS 27.2: ~#0091FE behind
    /// Save), never the untinted glass of its neighbours: AppKit tints the
    /// item's glass platter, which the window server composites and
    /// `cacheDisplay` leaves out.
    func testAMacCaptureFillsAProminentToolbarButtonWithTheAccentAsAFocusedWindowDraws() throws {
        let canvas = Canvas(Variant("mac", platform: "Mac", width: 600, height: 400), whole: false)
        defer { canvas.close() }
        canvas.place(NSHostingView(rootView: NavigationStack {
            Text("Body").frame(width: 600, height: 400).toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") {} }
                ToolbarItem(placement: .confirmationAction) { Button("Save") {}.buttonStyle(.borderedProminent) }
            }
        }))
        // The toolbar items' platters, in the frame's points from its bottom
        // left, as AppKit lays them out: Cancel leading, Save trailing.
        let frame = try XCTUnwrap(canvas.window.contentView?.superview)
        func platters(_ view: NSView) -> [NSView] {
            (String(describing: type(of: view)) == "NSToolbarPlatterView" ? [view] : []) + view.subviews.flatMap(platters)
        }
        let items = platters(frame).map { $0.convert($0.bounds, to: frame) }.sorted { $0.minX < $1.minX }
        XCTAssertEqual(items.count, 2, "platters: \(items)")
        let (cancel, save) = try (XCTUnwrap(items.first), XCTUnwrap(items.last))
        let (png, _, _) = try canvas.png()
        let image = try XCTUnwrap(NSBitmapImageRep(data: png))
        // The button's edge, beside its label: the platter's fill, in pixels.
        func fill(_ frame: CGRect) -> NSColor? {
            image.colorAt(x: Int((frame.minX + 6) * 2), y: image.pixelsHigh - Int(frame.midY * 2))?.usingColorSpace(.sRGB)
        }
        func accent(_ color: NSColor?) -> Bool {
            guard let color else { return false }
            return color.alphaComponent > 0.9 && color.blueComponent - color.redComponent > 0.5
        }
        XCTAssertTrue(accent(fill(save)), "Save at \(save) draws \(String(describing: fill(save))), not the accent")
        XCTAssertFalse(accent(fill(cancel)), "Cancel at \(cancel) draws the accent: \(String(describing: fill(cancel)))")
    }

    /// A Mac capture draws what a scroll view runs under the toolbar as a
    /// focused window on screen does: veiled by the window's ground and
    /// blurred, never sharp and whole. Measured with `screencapture -l` of a
    /// key window on macOS 27.3, red content (#FF2600) scrolled under the
    /// toolbar reads #FF9694 in its band with no inspector open (the scroll
    /// view's own pocket) and #FFDBDB with one (the title bar's hard pocket),
    /// whatever `.scrollEdgeEffectStyle` says; the window server composites
    /// both pockets' backdrops, which `cacheDisplay` leaves out (ADR 0024).
    func testAMacCaptureVeilsWhatScrollsUnderTheToolbarAsAFocusedWindowDraws() throws {
        for (inspector, green) in [(false, 0.59), (true, 0.86)] {
            let image = try scrolledUnderTheToolbar(inspector: inspector) {
                Color(red: 1, green: 0.15, blue: 0).frame(height: 2000)
            }
            let band = try XCTUnwrap(image.colorAt(x: 600, y: 40)?.usingColorSpace(.sRGB))
            let below = try XCTUnwrap(image.colorAt(x: 600, y: 400)?.usingColorSpace(.sRGB))
            XCTAssertEqual(band.greenComponent, green, accuracy: 0.07, "inspector \(inspector): the band draws \(band)")
            XCTAssertLessThan(below.greenComponent, 0.3, "inspector \(inspector): below the band \(below)")
        }
    }

    /// A Mac capture blurs what a scroll view runs under the toolbar, as the
    /// window server does: lines 2 points apart read as one grey there (a
    /// key window on macOS 27.3 spreads them 0.04 with no inspector open, 0
    /// with one), and stay black and white below it.
    func testAMacCaptureBlursWhatScrollsUnderTheToolbarAsAFocusedWindowDraws() throws {
        for inspector in [false, true] {
            let image = try scrolledUnderTheToolbar(inspector: inspector) {
                VStack(spacing: 0) {
                    ForEach(0..<500) { _ in
                        Color.black.frame(height: 2)
                        Color.white.frame(height: 2)
                    }
                }
            }
            // The spread of brightness down a column of 16 points, in pixels.
            func spread(from top: Int) -> Double {
                let values = (top..<top + 32).compactMap { image.colorAt(x: 600, y: $0)?.usingColorSpace(.sRGB)?.greenComponent }
                return (values.max() ?? 0) - (values.min() ?? 0)
            }
            XCTAssertLessThan(spread(from: 40), 0.06, "inspector \(inspector): lines under the toolbar are drawn sharp")
            XCTAssertGreaterThan(spread(from: 400), 0.8, "inspector \(inspector): lines below the toolbar are not drawn")
        }
    }

    /// A scroll pocket blurs by its backdrops' widest radius alone: a layer
    /// of another kind beside them in its effect, its own blur filter
    /// however wide, adds nothing to it.
    func testAScrollPocketBlursByItsBackdropsAlone() throws {
        let canvas = Canvas(Variant("mac", platform: "Mac", width: 880, height: 560), whole: false)
        defer { canvas.close() }
        canvas.place(NSHostingView(rootView: NavigationStack {
            ScrollView { Color.red.frame(height: 2000) }
                .defaultScrollAnchor(.bottom)
                .navigationTitle("Thread")
                .toolbar { ToolbarItem { Button("Add", systemImage: "plus") {} } }
        }))
        canvas.turn()
        let content = try XCTUnwrap(canvas.window.contentView)
        let frame = content.superview ?? content
        let radius = try XCTUnwrap(ScrollPocket.found(in: frame).first).radius
        let pocket = try XCTUnwrap(Canvas.views(in: frame).first { String(describing: type(of: $0)) == "NSScrollPocket" && !$0.isHiddenOrHasHiddenAncestor })
        let effect = try XCTUnwrap(pocket.layer?.sublayers?.first { $0.name == "v8" })
        let other = CALayer()
        other.filters = [try XCTUnwrap(CIFilter(name: "CIGaussianBlur", parameters: [kCIInputRadiusKey: radius + 50]))]
        effect.addSublayer(other)
        defer { other.removeFromSuperlayer() }
        XCTAssertEqual(try XCTUnwrap(ScrollPocket.found(in: frame).first).radius, radius)
    }

    /// A scroll pocket's radius is in points: at 2x it blurs twice as many
    /// pixels. A black and white edge, blurred by 4 points, reads grey a
    /// radius from it (a Gaussian of sigma 8 pixels, 8 pixels out: 0.84).
    func testAScrollPocketBlursByItsRadiusInPointsAtTheBitmapsScale() throws {
        let bounds = NSRect(x: 0, y: 0, width: 40, height: 20)
        let bitmap = try XCTUnwrap(NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: 80, pixelsHigh: 40, bitsPerSample: 8, samplesPerPixel: 4,
            hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0
        ))
        bitmap.size = bounds.size
        NSGraphicsContext.saveGraphicsState()
        defer { NSGraphicsContext.restoreGraphicsState() }
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
        NSColor.white.setFill()
        bounds.fill()
        NSColor.black.setFill()
        NSRect(x: 0, y: 0, width: 20, height: 20).fill()
        ScrollPocket(shape: bounds, radius: 4, ground: 0, appearance: try XCTUnwrap(NSAppearance(named: .aqua))).blur(bitmap, covering: bounds)
        NSGraphicsContext.current?.flushGraphics()
        let green = try XCTUnwrap(bitmap.colorAt(x: 48, y: 20)?.greenComponent)
        XCTAssertEqual(green, 0.84, accuracy: 0.08, "a radius right of the edge")
    }

    /// A Mac capture of `content` in a stack's scroll view scrolled to its
    /// foot, under a titled toolbar, an inspector beside it or not, as `help
    /// design`'s `wide` lays out a thread: its pixels at 2x, from the top left.
    private func scrolledUnderTheToolbar(inspector: Bool, @ViewBuilder _ content: @escaping () -> some View) throws -> NSBitmapImageRep {
        let canvas = Canvas(Variant("mac", platform: "Mac", width: 880, height: 560), whole: false)
        defer { canvas.close() }
        canvas.place(NSHostingView(rootView: NavigationStack {
            ScrollView { content() }
                .defaultScrollAnchor(.bottom)
                .navigationTitle("Thread")
                .inspector(isPresented: .constant(inspector)) { Text("Inspector") }
                .toolbar { ToolbarItem { Button("Add", systemImage: "plus") {} } }
        }))
        canvas.turn()
        let (png, _, _) = try canvas.png()
        return try XCTUnwrap(NSBitmapImageRep(data: png))
    }

    /// A Mac capture's title bar takes what the content's `toolbarBackground`
    /// for `.windowToolbar` asks, as an app's own window does (a
    /// `WindowGroup`'s, `screencapture -l` on macOS 27.3): hidden, the ground
    /// under it; a color, that color across the window unless hidden;
    /// `.visible` alone or nothing, the system's bar.
    func testAMacCapturesTitleBarTakesTheToolbarBackgroundItsContentAsksFor() throws {
        let blue = Color(red: 0, green: 0, blue: 1)
        for dark in [false, true] {
            let ground = dark ? [0x2B, 0x24, 0x1C] : [0xF4, 0xE9, 0xD6]
            func band(_ asked: Bar, inspector: Bool = true, x: Int = 300) throws -> [Int] {
                channels(try walled(ground: ground, inspector: inspector, dark: dark, bar: asked, clipped: false), x: x, y: 6)
            }
            XCTAssertEqual(try band(Bar(visibility: .hidden)), ground, "dark \(dark)")
            XCTAssertEqual(try band(Bar(visibility: .hidden), inspector: false), ground, "dark \(dark), no inspector")
            XCTAssertEqual(try band(Bar(color: blue)), [0, 0, 255], "dark \(dark)")
            XCTAssertEqual(try band(Bar(color: blue), x: 700), [0, 0, 255], "dark \(dark), over the inspector")
            XCTAssertEqual(try band(Bar(color: blue, visibility: .hidden)), ground, "dark \(dark)")
            XCTAssertNotEqual(try band(Bar(visibility: .visible)), ground, "dark \(dark): the system's bar")
        }
    }

    /// A Mac window's title over an app's own dark ground, light or dark:
    /// AppKit's semibold 15 pt, read with its size so `contrast` judges it,
    /// near black in light whatever `toolbarColorScheme` asks, as an app's
    /// own window draws it (`screencapture -l`, macOS 27.3), and light
    /// where the bar is given the dark appearance `help layout` writes.
    func testAMacCapturesTitleIsReadWithItsFontAndTakesTheBarsOwnAppearance() throws {
        let clay = Color(.sRGB, red: 0xA0 / 255, green: 0x47 / 255, blue: 0x2B / 255)
        for (dark, own, light) in [(false, false, false), (false, true, true), (true, false, true), (true, true, true)] {
            let variant = Variant("mac", platform: "Mac", width: 700, height: 300, dark: dark)
            let canvas = Canvas(variant, whole: false)
            defer { canvas.close() }
            canvas.place(NSHostingView(rootView: NavigationStack {
                clay.ignoresSafeArea()
                    .navigationTitle("November 29")
                    .toolbar { ToolbarItem { Button("Add", systemImage: "plus") {} } }
                    .toolbarColorScheme(.dark, for: .windowToolbar)
                    .modifier(Bar(visibility: .hidden))
                    .background { if own { DarkTitlebar() } }
            }.variant(variant)))
            canvas.turn()
            let elements = Evidence.elements(canvas.found(), png: try canvas.png(opaque: true).png, scale: 2, window: canvas.size, drawings: canvas.drawings)
            let title = try XCTUnwrap(elements.first { $0.id == "navigation-title" }, "\(elements)")
            let said = "dark \(dark), own \(own): \(title)"
            XCTAssertEqual(title.points, 15, said)
            XCTAssertEqual(title.weight, "semibold", said)
            XCTAssertEqual(title.background, "#A0472B", said)
            let red = try XCTUnwrap(title.foreground.flatMap { Int($0.dropFirst().prefix(2), radix: 16) }, said)
            XCTAssertTrue(light ? red > 0xE0 : red < 0x30, said)
        }
    }

    /// `help layout`'s dark bar.
    private struct DarkTitlebar: NSViewRepresentable {
        final class Setter: NSView {
            override func viewDidMoveToWindow() {
                super.viewDidMoveToWindow()
                window?.contentView?.superview?.subviews.first { String(describing: type(of: $0)) == "NSTitlebarContainerView" }?
                    .appearance = NSAppearance(named: .darkAqua)
            }
        }
        func makeNSView(context: Context) -> Setter { Setter() }
        func updateNSView(_ view: Setter, context: Context) {}
    }

    /// The title bar follows the content from one state to the next, and is
    /// the content's own where that set it on the window itself.
    func testAMacCapturesTitleBarFollowsItsContent() throws {
        let canvas = Canvas(Variant("mac", platform: "Mac", width: 880, height: 560), whole: false)
        defer { canvas.close() }
        let view = NSHostingView(rootView: AnyView(EmptyView()))
        func show(_ bar: Bar) {
            view.rootView = AnyView(NavigationStack { Color.green.navigationTitle("Wall").modifier(bar) })
            canvas.turn()
        }
        canvas.place(view)
        show(Bar())
        XCTAssertFalse(canvas.window.titlebarAppearsTransparent)
        XCTAssertEqual(canvas.barCleared, false)
        show(Bar(visibility: .hidden))
        XCTAssertTrue(canvas.window.titlebarAppearsTransparent)
        XCTAssertEqual(canvas.barCleared, true)
        show(Bar(color: .blue))
        XCTAssertEqual(canvas.barCleared, true, "a color of its own")
        show(Bar())
        XCTAssertFalse(canvas.window.titlebarAppearsTransparent)
        XCTAssertEqual(canvas.barCleared, false)
        canvas.window.titlebarAppearsTransparent = true
        show(Bar())
        XCTAssertTrue(canvas.window.titlebarAppearsTransparent, "set by the content itself")
    }

    /// A window's title bar has its foot told with a toolbar or none: a bare
    /// view on its own ground (a concept's sketch) shows the system's bar as
    /// a band ending there, and its ground alone once it clears the bar.
    func testAMacCaptureTellsItsTitleBarsFootWithNoToolbarItem() throws {
        let ground = Color(.sRGB, red: 0xA0 / 255, green: 0x47 / 255, blue: 0x2B / 255).ignoresSafeArea()
        func drawn(_ content: some View) throws -> (canvas: TideHost.Canvas, above: [Int], below: [Int]) {
            let canvas = Canvas(Variant("mac", platform: "Mac", width: 700, height: 300), whole: false)
            canvas.place(NSHostingView(rootView: content))
            canvas.turn()
            let foot = try XCTUnwrap(canvas.barFoot)
            let image = try XCTUnwrap(NSBitmapImageRep(data: try canvas.png(opaque: true).png))
            return (canvas, channels(image, x: 350, y: foot - 2), channels(image, x: 350, y: foot + 2))
        }
        let bare = try drawn(ground)
        defer { bare.canvas.close() }
        XCTAssertFalse(bare.canvas.found().contains { $0.role == "toolbar" })
        XCTAssertEqual(bare.canvas.barFoot, 32)
        XCTAssertEqual(bare.canvas.barCleared, false)
        XCTAssertEqual(bare.below, [0xA0, 0x47, 0x2B])
        XCTAssertNotEqual(bare.above, bare.below, "the system's bar")
        let cleared = try drawn(ground.modifier(Bar(visibility: .hidden)))
        defer { cleared.canvas.close() }
        XCTAssertEqual(cleared.canvas.barCleared, true)
        XCTAssertEqual(cleared.above, cleared.below, "the ground under the bar")
        let titled = try drawn(NavigationStack { ground.navigationTitle("Wall").toolbar { ToolbarItem { Button("Add", systemImage: "plus") {} } } })
        defer { titled.canvas.close() }
        let toolbar = try XCTUnwrap(titled.canvas.found().first { $0.role == "toolbar" })
        XCTAssertEqual(titled.canvas.barFoot, Int(toolbar.frame.maxY.rounded()), "the toolbar's own foot")
    }

    /// What a view asks of the bar is read, or told as not read.
    func testAToolbarBackgroundTheHostCannotReadIsAnApproximation() throws {
        let variant = Variant("mac", platform: "Mac", width: 300, height: 200)
        func told(_ view: NSView) -> Bool {
            let canvas = Canvas(variant, whole: false)
            defer { canvas.close() }
            canvas.place(view)
            XCTAssertEqual(canvas.barCleared, view is NSHostingView<Text> ? false : nil)
            return Canvas.approximations(of: variant).contains { $0.contains("toolbarBackground") }
        }
        XCTAssertTrue(told(NSView()))
        XCTAssertFalse(told(NSHostingView(rootView: Text("Body"))))
    }

    /// A scroll view clipped at the bar's foot runs nothing under the bar,
    /// and a capture lays no pocket over its column, as a live window does not.
    func testAMacCaptureDrawsNoPocketOfAClippedScrollView() throws {
        for dark in [false, true] {
            let ground = dark ? [0x2B, 0x24, 0x1C] : [0xF4, 0xE9, 0xD6]
            let image = try walled(ground: ground, inspector: false, dark: dark, bar: Bar(), clipped: true)
            XCTAssertEqual(channels(image, x: 440, y: 6), channels(image, x: 100, y: 6), "dark \(dark): the band over the column and beside it")
        }
    }

    /// A button in a window's toolbar over a saturated color is prominent
    /// by its glass's tint, never by the color under it (ADR 0053).
    func testAToolbarButtonOnAColoredGroundIsNotProminentByIt() throws {
        for dark in [false, true] {
            let canvas = Canvas(Variant("mac", platform: "Mac", width: 700, height: 300, dark: dark), whole: false)
            defer { canvas.close() }
            let wood = Color(.sRGB, red: 0xB0 / 255, green: 0x8D / 255, blue: 0x62 / 255)
            canvas.place(NSHostingView(rootView: NavigationStack {
                wood.ignoresSafeArea()
                    .toolbar {
                        ToolbarItem(placement: .navigation) { Button("Edit") {}.accessibilityIdentifier("stock") }
                        ToolbarItem { Button("Add", systemImage: "plus") {}.buttonStyle(.borderless).accessibilityIdentifier("borderless") }
                        ToolbarItem { Button("Sew", systemImage: "scissors") {}.buttonStyle(.borderedProminent).accessibilityIdentifier("prominent") }
                    }
                    .modifier(Bar(color: wood))
            }))
            canvas.turn()
            let found = canvas.found()
            let elements = Evidence.elements(found, png: try canvas.png(opaque: true).png, scale: 2, window: canvas.size, drawings: canvas.drawings)
            GroundButtons.check(elements, ["stock", "borderless", "prominent"], "dark \(dark)")
        }
    }

    /// `toolbarBackground` for the window's toolbar, as `color` and
    /// `visibility` say, none of it where both are nil.
    private struct Bar: ViewModifier {
        var color: Color?
        var visibility: Visibility?
        @ViewBuilder func body(content: Content) -> some View {
            switch (color, visibility) {
            case (nil, nil): content
            case (let color?, nil): content.toolbarBackground(color, for: .windowToolbar)
            case (nil, let visibility?): content.toolbarBackground(visibility, for: .windowToolbar)
            case (let color?, let visibility?): content.toolbarBackground(color, for: .windowToolbar).toolbarBackground(visibility, for: .windowToolbar)
            }
        }
    }

    /// The title bar's band in a Mac capture of a column scrolling over a
    /// wall of `ground`.
    private func walled(ground: [Int], inspector: Bool, dark: Bool, bar: Bar, clipped: Bool) throws -> NSBitmapImageRep {
        let canvas = Canvas(Variant("mac", platform: "Mac", width: 880, height: 560, dark: dark), whole: false)
        defer { canvas.close() }
        let scroll = ScrollView { Color.clear.frame(width: 200, height: 2000) }
        canvas.place(NSHostingView(rootView: NavigationStack {
            Group { if clipped { scroll.clipped() } else { scroll } }
                .frame(maxWidth: .infinity)
                .background(Color(red: Double(ground[0]) / 255, green: Double(ground[1]) / 255, blue: Double(ground[2]) / 255))
                .navigationTitle("Wall")
                .inspector(isPresented: .constant(inspector)) { Text("Inspector") }
                .toolbar { ToolbarItem { Button("Add", systemImage: "plus") {} } }
                .modifier(bar)
        }))
        canvas.turn()
        return try XCTUnwrap(NSBitmapImageRep(data: try canvas.png(Rect(x: 0, y: 0, width: 880, height: 20), opaque: true).png))
    }

    /// The color of `image`, at 2x, at a point from its top left.
    private func channels(_ image: NSBitmapImageRep, x: Int, y: Int) -> [Int] {
        guard let color = image.colorAt(x: x * 2, y: y * 2) else { return [] }
        return [color.redComponent, color.greenComponent, color.blueComponent].map { Int(($0 * 255).rounded()) }
    }

    /// A tinted glass narrower than it is tall is filled with corners no
    /// rounder than half its width, however large its corner radius: a
    /// 20×60 pt glass of radius 100 is a capsule standing up, its straight
    /// sides filled from 10 pt above its bottom.
    func testAMacCaptureRoundsANarrowTintedGlassByHalfItsWidth() throws {
        guard #available(macOS 26, *) else { throw XCTSkip("glass is macOS 26's") }
        let canvas = Canvas(Variant("mac", platform: "Mac", width: 600, height: 400), whole: false)
        defer { canvas.close() }
        let root = NSView(frame: NSRect(x: 0, y: 0, width: 600, height: 400))
        let glass = NSGlassEffectView(frame: NSRect(x: 100, y: 100, width: 20, height: 60))
        glass.cornerRadius = 100
        glass.tintColor = NSColor(srgbRed: 1, green: 0, blue: 0, alpha: 1)
        root.addSubview(glass)
        canvas.place(root)
        let frame = try XCTUnwrap(canvas.window.contentView?.superview)
        let shape = glass.convert(glass.bounds, to: frame)
        let (png, _, _) = try canvas.png()
        let image = try XCTUnwrap(NSBitmapImageRep(data: png))
        // A point of the frame, from its bottom left: the tint there or not.
        func tinted(_ x: Double, _ y: Double) -> Bool {
            guard let c = image.colorAt(x: Int(x * 2), y: image.pixelsHigh - Int(y * 2))?.usingColorSpace(.sRGB) else { return false }
            return c.alphaComponent > 0.9 && c.redComponent - c.blueComponent > 0.5
        }
        XCTAssertTrue(tinted(shape.midX, shape.midY), "the glass at \(shape) is not tinted")
        XCTAssertTrue(tinted(shape.minX + 1, shape.minY + 8), "the glass at \(shape) is rounder than half its width")
        XCTAssertFalse(tinted(shape.minX + 0.5, shape.minY + 0.5), "the glass at \(shape) has a square corner")
    }

    /// `tide-host` records the SDK it was built with, as an app Xcode builds
    /// does (ADR 0024): its toolbar lays out as the same app's run normally.
    func testTheMacHostRecordsTheSDKItWasBuiltWith() throws {
        let binary = Bundle(for: HostTests.self).bundleURL.deletingLastPathComponent().appendingPathComponent("tide-host")
        let shown = try Command.run(["xcrun", "vtool", "-show-build", binary.path]).output
        let sdk = try Command.run(["xcrun", "--sdk", "macosx", "--show-sdk-version"]).output.trimmingCharacters(in: .whitespacesAndNewlines)
        let recorded = shown.split(separator: "\n").map { $0.trimmingCharacters(in: .whitespaces) }.first { $0.hasPrefix("sdk ") }
        XCTAssertEqual(recorded, "sdk \(sdk)", "tide-host's build version: \(shown)")
    }

    /// The macOS host's own code is optimised in its debug build (ADR 0052).
    func testTheMacHostsOwnCodeIsOptimised() throws {
        let binary = Bundle(for: HostTests.self).bundleURL.deletingLastPathComponent().appendingPathComponent("tide-host")
        XCTAssertTrue(try IOSHostSetupTests.optimised(binary))
    }

    /// A split view's sidebar is drawn as a focused window shows it, light
    /// or dark: its glass over the window's background, its rows and its
    /// toggle over that in the window's appearance, never the black
    /// `cacheDisplay` leaves where the window server composites the glass
    /// (macOS 26 and later, the host built with that SDK).
    func testAMacCaptureDrawsTheSidebarsGlassAndItsRows() throws {
        for dark in [false, true] {
            let canvas = Canvas(Variant("mac", platform: "Mac", width: 800, height: 600, dark: dark), whole: false)
            defer { canvas.close() }
            canvas.place(NSHostingView(rootView: NavigationSplitView {
                List { Text("Soup") }
            } detail: {
                Text("Body")
            }.frame(width: 800, height: 600)))
            let found = canvas.found()
            let (png, _, _) = try canvas.png(opaque: true)
            let path = out.appendingPathComponent("sidebar-\(dark).png")
            try Session.write(png, to: path)
            let pixels = try Pixels(path.path)
            func background(_ pixel: Pixels.RGB) -> Bool { dark ? max(pixel.red, pixel.green, pixel.blue) < 0.3 : min(pixel.red, pixel.green, pixel.blue) > 0.8 }
            func ink(_ pixel: Pixels.RGB) -> Bool { dark ? min(pixel.red, pixel.green, pixel.blue) > 0.6 : max(pixel.red, pixel.green, pixel.blue) < 0.4 }
            func within(_ frame: CGRect) -> [Pixels.RGB] { pixels.within(x: frame.minX, y: frame.minY, width: frame.width, height: frame.height) }
            let sidebar = try XCTUnwrap(found.first { $0.role == "sidebar" }, "\(found.map(\.role))")
            let pane = within(CGRect(x: 4, y: sidebar.frame.height - 60, width: sidebar.frame.width - 8, height: 40))
            XCTAssertTrue(pane.allSatisfy(background), "dark \(dark): the sidebar's glass below its rows: \(Array(Set(pane.map { "\($0.red) \($0.green) \($0.blue)" })).prefix(4))")
            for (name, element) in [("row", found.first { $0.text == "Soup" }), ("toggle", found.first { $0.label == "Hide Sidebar" })] {
                let drawn = within(try XCTUnwrap(element, "no \(name): \(found.map { $0.label ?? $0.text ?? $0.role })").frame)
                XCTAssertTrue(drawn.contains(where: ink) && drawn.contains(where: background), "dark \(dark): the \(name) drawn over the glass at \(element!.frame)")
            }
        }
    }

    /// A sidebar's rows are drawn as the window server paints their
    /// vibrancy, light or dark: the selected row of a list without focus
    /// (a detail's field holds it) in the unemphasised grey, its label
    /// readable over it; a `.secondary` symbol and line in the secondary
    /// grey, never left out or drawn in the label's color. The selected
    /// row's button is recorded selected, as its cell is.
    func testAMacCaptureDrawsASidebarsVibrantRowsAndRecordsTheSelectedOne() throws {
        for dark in [false, true] {
            let canvas = Canvas(Variant("mac", platform: "Mac", width: 800, height: 600, dark: dark), whole: false)
            defer { canvas.close() }
            canvas.place(NSHostingView(rootView: NavigationSplitView {
                List(selection: .constant("a")) {
                    Button {} label: {
                        HStack { Image(systemName: "map"); VStack(alignment: .leading) { Text("Lake loop"); Text("7 km").foregroundStyle(.secondary) } }
                    }.buttonStyle(.plain).accessibilityElement(children: .combine).accessibilityIdentifier("row-a").tag("a")
                    Button {} label: {
                        HStack { Image(systemName: "map").foregroundStyle(.secondary); Text("9 km").foregroundStyle(.secondary) }
                    }.buttonStyle(.plain).accessibilityElement(children: .combine).accessibilityIdentifier("row-b").tag("b")
                }
            } detail: {
                Text("Body")
            }.frame(width: 800, height: 600)))
            canvas.window.makeFirstResponder(nil)
            canvas.turn()
            let found = canvas.found()
            let path = out.appendingPathComponent("rows-\(dark).png")
            try Session.write(try canvas.png(opaque: true).png, to: path)
            let pixels = try Pixels(path.path)
            func gray(_ frame: CGRect) -> [Double] {
                pixels.within(x: frame.minX, y: frame.minY, width: frame.width, height: frame.height).map { ($0.red + $0.green + $0.blue) / 3 }
            }
            let (selected, other) = try (XCTUnwrap(found.first { $0.id == "row-a" }, "\(found)"), XCTUnwrap(found.first { $0.id == "row-b" }))
            XCTAssertTrue(selected.selected, "dark \(dark): the selected row's button: \(selected)")
            XCTAssertFalse(other.selected)
            // Right of the row's text: the selection's fill alone.
            let fill = gray(CGRect(x: selected.frame.maxX - 6, y: selected.frame.midY - 2, width: 4, height: 4))
            let grey = dark ? 0.15...0.4 : 0.8...0.97
            XCTAssertTrue(fill.allSatisfy(grey.contains), "dark \(dark): the unemphasised selection at \(selected.frame): \(Set(fill))")
            let label = gray(selected.frame)
            XCTAssertTrue(label.contains { dark ? $0 > 0.85 : $0 < 0.25 }, "dark \(dark): no label over the selection at \(selected.frame)")
            // The secondary row: its symbol, first, and its line, all in
            // the secondary grey.
            let symbol = gray(CGRect(x: other.frame.minX, y: other.frame.minY, width: 22, height: other.frame.height))
            let secondary = dark ? 0.3...0.6 : 0.45...0.75
            XCTAssertTrue(symbol.contains(where: secondary.contains), "dark \(dark): the secondary symbol at \(other.frame) is not drawn: \(Set(symbol))")
            let line = gray(other.frame)
            XCTAssertFalse(line.contains { dark ? $0 > 0.75 : $0 < 0.35 }, "dark \(dark): the secondary row at \(other.frame) draws in the label's color")
        }
    }

    /// A list row with a `.badge` is read with its own words as its text,
    /// as one with none is: macOS gives the badge as the row's value.
    func testAMacRowWithABadgeIsReadWithItsOwnWords() {
        Accessibility.enable()
        let canvas = Canvas(Variant("mac", platform: "Mac", width: 800, height: 600), whole: false)
        defer { canvas.close() }
        canvas.place(NSHostingView(rootView: NavigationSplitView {
            List(selection: .constant("a")) {
                Text("December 2026").badge(3).tag("a")
                Text("November 2026").badge(Text("new")).tag("b")
                Text("October 2026").tag("c")
                Label("Archive", systemImage: "archivebox").badge(12).tag("d")
            }
        } detail: {
            Text("Body")
        }.frame(width: 800, height: 600)))
        for _ in 0..<5 { canvas.turn() }
        let found = canvas.found()
        let rows = found.filter { $0.role == "text" && $0.frame.maxX < 200 }
        XCTAssertEqual(rows.map(\.text), ["December 2026", "November 2026", "October 2026", "Archive"], "\(found)")
        XCTAssertEqual(rows.map(\.label), rows.map(\.text))
        XCTAssertEqual(rows.map(\.value), ["3", "new", nil, "12"])
        XCTAssertEqual(rows.map { $0.font?.points }, [13, 13, 13, 13])
    }

    /// A figure the app makes one element of, a text by its trait, keeps the
    /// value the app gives it, as it is read on iPhone and iPad
    /// (`SimulatorTests`); a text given none has none.
    func testAMacTextTheAppGivesAValueHasIt() throws {
        Accessibility.enable()
        let canvas = Canvas(Variant("mac", platform: "Mac", width: 600, height: 500), whole: false)
        defer { canvas.close() }
        canvas.place(NSHostingView(rootView: ValuedTexts().background(.white)))
        for _ in 0..<5 { canvas.turn() }
        try ValuedTexts.check(Evidence.elements(canvas.found(), png: try canvas.png(opaque: true).png, scale: 2, window: CGSize(width: 600, height: 500)), "macOS")
    }

    /// A value the app draws, a drawing one adjusts and a slider are read
    /// with the values the app gives them, as on iPhone and iPad
    /// (`SimulatorTests`).
    func testAMacSliderAndADrawnControlHaveTheValuesTheAppGivesThem() throws {
        Accessibility.enable()
        let canvas = Canvas(Variant("mac", platform: "Mac", width: 600, height: 500), whole: false)
        defer { canvas.close() }
        canvas.place(NSHostingView(rootView: DrawnDials().background(.white)))
        for _ in 0..<5 { canvas.turn() }
        try DrawnDials.check(Evidence.elements(canvas.found(), png: try canvas.png(opaque: true).png, scale: 2, window: CGSize(width: 600, height: 500)), "macOS")
    }

    /// The sidebar sets each text of a row to one line: one whose words are
    /// wider than its frame, drawn with an ellipsis, is `truncated`, as on
    /// iOS (a wear line cut in a QA trial of 0.1.90), on the selected row's
    /// accent or not; and the row's button whose label combines such a
    /// line (Eger's `item-first`). The title given `.lineLimit(nil)`, a
    /// short line, one read by a longer name than it draws, and a row whose
    /// own words end in an ellipsis are not; read across the row or in
    /// each text the canvas tells it draws.
    func testAMacSidebarRowsTextCutToOneLineIsTruncated() throws {
        Accessibility.enable()
        let canvas = Canvas(Variant("mac", platform: "Mac", width: 800, height: 600), whole: false)
        defer { canvas.close() }
        canvas.place(NSHostingView(rootView: NavigationSplitView {
            List(selection: .constant("a")) {
                VStack(alignment: .leading) {
                    Text("Chain, the one on the touring bicycle").lineLimit(nil).accessibilityIdentifier("title")
                    Text("Replace soon, 2,650 of 3,000 km, spare on hand").accessibilityIdentifier("cut")
                }.tag("a")
                VStack(alignment: .leading) {
                    Text("Tyres").accessibilityIdentifier("short")
                    Text("3/4").accessibilityLabel(Text("three of four checks are done")).accessibilityIdentifier("renamed")
                }.tag("b")
                VStack(alignment: .leading) {
                    Text("Brake pads")
                    Text("Kept: 1,200 of 4,000 km, a spare set on hand").accessibilityIdentifier("cut-unselected")
                }.tag("c")
                ForEach([("row-cut", "Replace soon, 2,650 of 3,000 km, spare on hand"), ("row-whole", "4,100 km"), ("row-said", "Counting…")], id: \.0) { id, line in
                    Button {} label: {
                        Label {
                            VStack(alignment: .leading, spacing: 4) {
                                Text("Rear tyre, Schwalbe Marathon").lineLimit(nil)
                                Capsule().fill(.orange).frame(height: 6)
                                Text(line).font(.caption)
                            }
                        } icon: { Image(systemName: "circle") }
                        .accessibilityElement(children: .combine).accessibilityIdentifier(id)
                    }.buttonStyle(.plain).tag(id)
                }
            }
        } detail: {
            Text("Body")
        }.frame(width: 800, height: 600)))
        for _ in 0..<5 { canvas.turn() }
        let found = canvas.found()
        let png = try canvas.png(opaque: true).png
        let ids = ["title", "cut", "short", "renamed", "cut-unselected", "row-cut", "row-whole", "row-said"]
        // Read across each row, and in each text the canvas tells it draws.
        for drawings in [Drawings(), canvas.drawings] {
            let elements = Evidence.elements(found, png: png, scale: 2, window: CGSize(width: 800, height: 600), drawings: drawings)
            XCTAssertEqual(elements.filter { ids.contains($0.id) }.map(\.id), ids, "\(found)")
            XCTAssertEqual(elements.filter(\.misfits).map(\.id), ["cut", "cut-unselected", "row-cut"], "\(drawings.words) \(elements.filter { ids.contains($0.id) })")
        }
    }

    /// A one-line text in a List row whose words are wider than its frame,
    /// drawn with an ellipsis, is `truncated`, though the row clips the
    /// ellipsis's last dot: a timer's readout, `Text("3:00")` at 96 pt
    /// rounded semibold held to one line under a 200 pt cup in a 200 pt
    /// wide inset List clipped 17 pt short of its edge, as the trial's
    /// scroller clipped it, drawn "3:.." and half a dot (a 2026-12-20
    /// QA trial of 0.1.155, the starter's `wide` inspector). The same
    /// readout in a List wide enough is not.
    func testAMacListRowsOneLineTextCutWithAnEllipsisIsTruncated() throws {
        Accessibility.enable()
        let canvas = Canvas(Variant("mac", platform: "Mac", width: 600, height: 400), whole: false)
        defer { canvas.close() }
        canvas.place(NSHostingView(rootView: HStack(spacing: 0) {
            ForEach([("readout", 200.0), ("whole", 400.0)], id: \.0) { id, width in
                List {
                    VStack(spacing: 8) {
                        Circle().fill(.gray.opacity(0.2)).frame(width: 200, height: 200)
                        Text(verbatim: "3:00").font(.system(size: 96, weight: .semibold, design: .rounded)).lineLimit(1).accessibilityIdentifier(id)
                    }.frame(maxWidth: .infinity)
                }.listStyle(.inset).frame(width: width).mask(alignment: .leading) { Rectangle().frame(width: width - 17) }
            }
        }.frame(width: 600, height: 400)))
        for _ in 0..<5 { canvas.turn() }
        let found = canvas.found()
        let png = try canvas.png(opaque: true).png
        let elements = Evidence.elements(found, png: png, scale: 2, window: CGSize(width: 600, height: 400), drawings: canvas.drawings)
        let readouts = elements.filter { ["readout", "whole"].contains($0.id) }
        XCTAssertEqual(readouts.map(\.id), ["readout", "whole"], "\(found)")
        XCTAssertEqual(readouts.map(\.truncated), [true, false], "\(found.filter { ["readout", "whole"].contains($0.id ?? "") }) \(canvas.drawings.words)")
    }

    /// A Mac sidebar row of a thread, its name over the last turn held to
    /// two lines (`.lineLimit(2)`, Xalca's, a QA trial of 0.1.147), its
    /// texts combined in its button: the turn's ellipsis on its last line
    /// is no cut. The same turn held to one line is.
    func testAMacRowsTurnHeldToTwoLinesIsNotTruncated() throws {
        Accessibility.enable()
        let canvas = Canvas(Variant("mac", platform: "Mac", width: 800, height: 600), whole: false)
        defer { canvas.close() }
        let turn = "Wonderful. Is the red still as deep as the sample you showed me at the market last week, or has it faded?"
        canvas.place(NSHostingView(rootView: NavigationSplitView {
            List(selection: .constant("none")) {
                ForEach([("two", 2), ("one", 1)], id: \.0) { id, lines in
                    Button {} label: {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Ilyas Rahimov").font(.subheadline.weight(.semibold))
                            Text(turn).font(.footnote).foregroundStyle(.secondary).lineLimit(lines)
                        }
                        .accessibilityElement(children: .combine).accessibilityIdentifier(id)
                    }.buttonStyle(.plain).tag(id)
                }
            }
        } detail: {
            Text("Body")
        }.frame(width: 800, height: 600)))
        for _ in 0..<5 { canvas.turn() }
        let found = canvas.found()
        let elements = Evidence.elements(found, png: try canvas.png(opaque: true).png, scale: 2, window: CGSize(width: 800, height: 600), drawings: canvas.drawings)
        let rows = elements.filter { ["two", "one"].contains($0.id) }
        XCTAssertEqual(rows.map(\.id), ["two", "one"], "\(found)")
        XCTAssertEqual(rows.map(\.truncated), [false, true], "\(canvas.drawings.words) \(rows)")
        XCTAssertEqual(rows.map(\.broken), [nil, nil], "\(rows)")
    }

    /// A text wrapped in a frame narrower than one of its words is broken
    /// inside it ("kilekasvuhoon/es"), on the Mac as on iOS: a `Text` held
    /// to three lines, and the button a bed of Peenar's plan draws it in
    /// (`item-11` of a QA trial of 0.1.108), its name said as its own, and
    /// one whose label joins its texts. One wrapped between its words, and a
    /// button whose long name it draws none of, are not. The Mac says a
    /// label set by `.accessibilityLabel` in its system font, whatever the
    /// button draws: the bed draws it so. Nor is a figure drawn whole and
    /// labelled with longer words (`count.total` of a QA trial of 0.1.186).
    func testAMacTextBrokenInsideAWordIsTruncated() throws {
        Accessibility.enable()
        let canvas = Canvas(Variant("mac", platform: "Mac", width: 600, height: 400), whole: false)
        defer { canvas.close() }
        canvas.place(NSHostingView(rootView: VStack(alignment: .leading, spacing: 12) {
            Text("Tomatid kilekasvuhoones").lineLimit(3).frame(width: 87, alignment: .leading).accessibilityIdentifier("name")
            Button {} label: {
                Text("Tomatid kilekasvuhoones").lineLimit(3)
                    .padding(6).frame(width: 87, height: 59, alignment: .topLeading)
                    .background(Color.orange.opacity(0.3), in: RoundedRectangle(cornerRadius: 4)).contentShape(RoundedRectangle(cornerRadius: 4))
            }.buttonStyle(.plain).accessibilityLabel("Tomatid kilekasvuhoones, Viljad").accessibilityValue("Kasvab").accessibilityIdentifier("bed")
            Button {} label: {
                VStack(alignment: .leading, spacing: 0) { Text("Tomatid kilekasvuhoones").lineLimit(3); Text("Kasvab") }
                    .frame(width: 87, height: 70, alignment: .topLeading).contentShape(Rectangle())
            }.buttonStyle(.plain).accessibilityIdentifier("joined")
            Text("Tomatid kilekasvuhoones").frame(width: 200, alignment: .leading).accessibilityIdentifier("whole")
            HStack {
                Text(verbatim: "66").font(.largeTitle.bold()).monospacedDigit().contentTransition(.numericText(value: 66))
                    .accessibilityLabel(Text(verbatim: "67-manta 66")).accessibilityIdentifier("figure")
                Text(verbatim: "66").font(.largeTitle.bold()).monospacedDigit().contentTransition(.numericText(value: 66))
                    .accessibilityLabel(Text(verbatim: "Count Tonight")).accessibilityIdentifier("total")
            }
            Button {} label: { Image(systemName: "trash") }
                .accessibilityLabel("Remove every bed of the plan").accessibilityIdentifier("icon")
        }.frame(width: 600, height: 400)))
        for _ in 0..<5 { canvas.turn() }
        let found = canvas.found()
        let ids = ["name", "bed", "joined", "whole", "figure", "total", "icon"]
        let elements = Evidence.elements(found, png: try canvas.png(opaque: true).png, scale: 2, window: CGSize(width: 600, height: 400), drawings: canvas.drawings)
        XCTAssertEqual(elements.filter { ids.contains($0.id) }.map(\.id), ids, "\(found)")
        XCTAssertEqual(elements.filter(\.misfits).map(\.id), ["name", "bed", "joined"], "\(elements.filter { ids.contains($0.id) })")
    }

    /// A text combining others is broken by a word of one of them, never by
    /// the comma its label puts between two, which it does not draw: a label
    /// over a shorter value, "Inside" over "None", each whole in a frame as
    /// wide as the wider (a 2026-12-24 QA trial of 0.1.223), is not. One
    /// whose "Strawberries" is drawn "Strawb/erries" is, over its value or
    /// under its label, close to it or far.
    func testAMacTextCombiningTextsIsBrokenOnlyInsideAWordOfOne() throws {
        Accessibility.enable()
        let canvas = Canvas(Variant("mac", platform: "Mac", width: 600, height: 500), whole: false)
        defer { canvas.close() }
        func fact(_ label: String, _ value: String, spacing: CGFloat = 2) -> some View {
            VStack(alignment: .leading, spacing: spacing) {
                Text(verbatim: label).font(.subheadline)
                Text(verbatim: value).font(.body)
            }.fixedSize(horizontal: false, vertical: true).accessibilityElement(children: .combine)
        }
        canvas.place(NSHostingView(rootView: VStack(alignment: .leading, spacing: 12) {
            fact("Inside", "None").accessibilityIdentifier("inside")
            fact("For", "Us").accessibilityIdentifier("for")
            fact("Size", "M").accessibilityIdentifier("size")
            fact("Inside", "Strawberries").frame(width: 60, alignment: .leading).accessibilityIdentifier("value")
            fact("Strawberries", "None").frame(width: 50, alignment: .leading).accessibilityIdentifier("label")
            fact("Inside", "Strawberries", spacing: 40).frame(width: 60, alignment: .leading).accessibilityIdentifier("apart")
        }.frame(width: 600, height: 500)))
        for _ in 0..<5 { canvas.turn() }
        let ids = ["inside", "for", "size", "value", "label", "apart"]
        let elements = Evidence.elements(canvas.found(), png: try canvas.png(opaque: true).png, scale: 2, window: CGSize(width: 600, height: 500), drawings: canvas.drawings).filter { ids.contains($0.id) }
        XCTAssertEqual(elements.map(\.id), ids, "\(elements)")
        XCTAssertEqual(elements.filter { $0.broken == true }.map(\.id), ["value", "label", "apart"], "\(elements)")
    }

    /// A button labelled by `.accessibilityLabel` is judged in the font it
    /// draws, which the Mac does not say: it says such a label in its
    /// system's 13 pt regular, as Peenar's bed `item-11` of a QA trial of
    /// 0.1.108 drawn in footnote semibold was. One drawing "Tomatid
    /// kilekasvuhoones" whole on two lines in footnote semibold, 87 × 59,
    /// is not truncated, and its font is footnote's 10 pt semibold; one
    /// drawing its words in the 13 pt regular it says keeps that.
    func testAMacButtonLabelledByAccessibilityIsJudgedInTheFontItDraws() throws {
        Accessibility.enable()
        let canvas = Canvas(Variant("mac", platform: "Mac", width: 600, height: 400), whole: false)
        defer { canvas.close() }
        canvas.place(NSHostingView(rootView: VStack(alignment: .leading, spacing: 12) {
            Button {} label: {
                Text("Tomatid kilekasvuhoones").font(.footnote.weight(.semibold)).lineLimit(3)
                    .frame(width: 87, height: 59, alignment: .topLeading)
                    .background(Color.orange.opacity(0.3), in: RoundedRectangle(cornerRadius: 4)).contentShape(RoundedRectangle(cornerRadius: 4))
            }.buttonStyle(.plain).accessibilityLabel("Tomatid kilekasvuhoones, Viljad").accessibilityValue("Kasvab").accessibilityIdentifier("bed")
            Button {} label: { Text("Drawn body") }.buttonStyle(.plain).accessibilityLabel("Said body").accessibilityIdentifier("body")
        }.frame(width: 600, height: 400)))
        for _ in 0..<5 { canvas.turn() }
        let found = canvas.found()
        XCTAssertEqual(found.filter { ["bed", "body"].contains($0.id) }.map(\.font),
                       [TextFont(name: ".SFNS-Semibold", points: 10), TextFont(name: ".SFNS-Regular", points: 13)], "\(found)")
        let elements = Evidence.elements(found, png: try canvas.png(opaque: true).png, scale: 2, window: CGSize(width: 600, height: 400), drawings: canvas.drawings)
        XCTAssertEqual(elements.filter { $0.id == "bed" }.map(\.misfits), [false], "\(elements)")
    }

    /// A button whose label combines texts drawn in several fonts is judged
    /// by the texts it draws, not by one of their fonts: a turn of Ata's
    /// thread (`item-third` of a QA trial of 0.1.115), its question in
    /// subheadline, its year in footnote semibold and its wrapped answer
    /// in body, drawn whole. Each text is set in its own font, and its
    /// `points` are those most of its words are set in, the answer's 13,
    /// not the year's 10; no line it draws is held to the width its
    /// widest text needs on one line, which every wrapped line of the
    /// answer is narrower than: it is not truncated.
    func testAMacButtonCombiningTextsInSeveralFontsIsNotHeldToItsWidestTextsLine() throws {
        Accessibility.enable()
        let canvas = Canvas(Variant("mac", platform: "Mac", width: 600, height: 400), whole: false)
        defer { canvas.close() }
        canvas.place(NSHostingView(rootView: VStack(alignment: .leading, spacing: 12) {
            Button {} label: {
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Spacer(minLength: 120)
                        Text(verbatim: "How did you meet Grandma?").font(.subheadline).foregroundStyle(.white)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.horizontal, 12).padding(.vertical, 8)
                            .background(Color.accentColor, in: RoundedRectangle(cornerRadius: 16))
                    }
                    HStack(alignment: .firstTextBaseline, spacing: 12) {
                        Text(verbatim: "1969").font(.footnote.monospacedDigit().weight(.semibold)).foregroundStyle(.secondary)
                            .frame(width: 44, alignment: .leading)
                        Text(verbatim: "At the Victoria Hall dance on a Saturday in March. She was with her sister and wouldn't dance with me until I'd asked three times. I walked her home in the rain to Pellon Lane and missed the last bus back.")
                            .font(.body).fixedSize(horizontal: false, vertical: true).frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                .padding(8).frame(width: 471, alignment: .leading).contentShape(Rectangle())
                .accessibilityElement(children: .combine)
            }.buttonStyle(.plain).accessibilityIdentifier("turn")
        }.frame(width: 600, height: 400, alignment: .topLeading)))
        for _ in 0..<5 { canvas.turn() }
        let found = canvas.found()
        let turn = try XCTUnwrap(found.first { $0.id == "turn" }, "\(found)")
        XCTAssertEqual(turn.font, TextFont(name: ".SFNS-Regular", points: 13), "\(turn)")
        XCTAssertNil(turn.needs, "\(turn)")
        let elements = Evidence.elements(found, png: try canvas.png(opaque: true).png, scale: 2, window: CGSize(width: 600, height: 400), drawings: canvas.drawings)
        XCTAssertEqual(elements.filter { $0.id == "turn" }.map(\.misfits), [false], "\(elements)")
    }

    /// A readout combined with its words for VoiceOver keeps its figure's
    /// size beside its words' (Kapoaka's 96 pt numeral over lines of 17 and
    /// 15 pt, a QA trial of 0.1.197); a text of one size says it once. So
    /// does a button under a label of its own: its name's size, over a
    /// smaller line or alone, never that of the chevron joined to it.
    func testAMacReadoutCombinedWithItsWordsKeepsItsFiguresSize() throws {
        Accessibility.enable()
        let canvas = Canvas(Variant("mac", platform: "Mac", width: 600, height: 400), whole: false)
        defer { canvas.close() }
        canvas.place(NSHostingView(rootView: VStack(alignment: .leading) {
            VStack(alignment: .leading) {
                Text(verbatim: "5").font(.system(size: 96, weight: .bold))
                Text(verbatim: "tins to go in").font(.system(size: 17))
                Text(verbatim: "7 of 12 in the pot").font(.system(size: 15))
            }.accessibilityElement(children: .combine).accessibilityIdentifier("readout")
            Text(verbatim: "Other Pots").font(.system(size: 15)).accessibilityIdentifier("plain")
            ForEach(["lined", "named"], id: \.self) { id in
                Button {} label: {
                    VStack(alignment: .leading) {
                        Text(verbatim: "Grenadine\u{2060}\u{00A0}").font(.system(size: 34, weight: .semibold)) + Text(Image(systemName: "chevron.forward")).font(.system(size: 20))
                        if id == "lined" { Text(verbatim: "3 cups left").font(.system(size: 15)) }
                    }
                }.buttonStyle(.plain).accessibilityLabel(Text(verbatim: "Grenadine")).accessibilityIdentifier(id)
            }
        }.frame(width: 600, height: 400)))
        for _ in 0..<5 { canvas.turn() }
        let elements = Evidence.elements(canvas.found(), png: try canvas.png(opaque: true).png, scale: 2, window: CGSize(width: 600, height: 400), drawings: canvas.drawings)
        let texts = elements.filter { ["readout", "plain", "lined", "named"].contains($0.id) }
        XCTAssertEqual(texts.map(\.points), [15, 15, 15, 34], "\(elements)")
        XCTAssertEqual(texts.map(\.largest), [96, nil, 34, nil], "\(elements)")
    }

    /// A label's run said in a font its control draws keeps it, and one
    /// said in a font it draws none of is read in the least it draws: a
    /// row's name said and drawn in 20 pt bold beside a line said in 17 pt
    /// and drawn in 15 (Tij's, a QA trial of 0.1.156). A label whose every
    /// said font is drawn, or that draws none, is read as said.
    func testEachRunOfALabelIsReadInTheFontItIsDrawnIn() {
        let (bold, said, drawn) = ((".SFUI-Bold", 20.0), (".SFUI-Regular", 17.0), (".SFUI-Regular", 15.0))
        let fonts = DrawnFonts.drawing(said: [bold, said, nil], shown: [bold, drawn, drawn])
        XCTAssertEqual(fonts?.map(\.name), [bold.0, drawn.0, drawn.0])
        XCTAssertEqual(fonts?.map(\.points), [20, 15, 15])
        XCTAssertNil(DrawnFonts.drawing(said: [bold, drawn], shown: [bold, drawn]))
        XCTAssertNil(DrawnFonts.drawing(said: [said], shown: []))
    }

    /// The font of a symbol inline in a control's text is none of its
    /// words': a name in 15 pt semibold joined to an 11 pt chevron, over a
    /// line in 15 pt and a chevron alone, their size set around them, is
    /// read in 15 pt, not in the chevron's, written left to right or right
    /// to left, whose chevron the PDF does not say is one.
    func testASymbolInlineInALabelGivesItsWordsNoFont() throws {
        Accessibility.enable()
        let canvas = Canvas(Variant("mac", platform: "Mac", width: 600, height: 400), whole: false)
        defer { canvas.close() }
        let chevron = Text(Image(systemName: "chevron.forward")).font(.system(size: 11, weight: .semibold))
        let names = ["latin": "Haji Parwan", "dari": "حبیب · ۲۷ قوس"]
        canvas.place(NSHostingView(rootView: VStack {
            ForEach(names.sorted { $0.key < $1.key }, id: \.key) { id, name in
                Button {} label: {
                    VStack(alignment: .trailing) {
                        (Text(verbatim: name + "\u{2060}\u{00A0}") + chevron).fontWeight(.semibold)
                        Text(verbatim: "Jan 8")
                        chevron
                    }.font(.system(size: 15))
                }.buttonStyle(.plain).accessibilityLabel(Text(verbatim: name + ", Jan 8")).accessibilityIdentifier(id)
            }
        }.frame(width: 600, height: 400)))
        for _ in 0..<5 { canvas.turn() }
        let found = canvas.found().filter { names.keys.contains($0.id ?? "") }
        XCTAssertEqual(found.map(\.font?.points), [15, 15], "\(found)")
        XCTAssertEqual(found.map(\.largest), [15, 15], "\(found)")
    }

    /// The lines a flipped layer draws are read top to bottom, wherever its
    /// bounds begin, as those of one that is not flipped are.
    func testTheLinesOfAFlippedLayerAreRead() {
        final class Lettering: CALayer {
            override func draw(in context: CGContext) {
                let flipped = contentsAreFlipped()
                context.textMatrix = CGAffineTransform(scaleX: 1, y: flipped ? -1 : 1)
                for (index, line) in ["Ustad", "Bachal"].enumerated() {
                    let down = 20 + CGFloat(index) * 25
                    context.textPosition = CGPoint(x: 5, y: flipped ? bounds.minY + down : bounds.maxY - down)
                    CTLineDraw(CTLineCreateWithAttributedString(NSAttributedString(string: line, attributes: [.font: NSFont.systemFont(ofSize: 17)])), context)
                }
            }
        }
        for (flipped, top) in [(false, 0), (true, 0), (true, 30)] {
            let layer = Lettering()
            layer.isGeometryFlipped = flipped
            layer.bounds = CGRect(x: 0, y: top, width: 100, height: 60)
            XCTAssertEqual(layer.contentsAreFlipped(), flipped)
            XCTAssertEqual(DrawnFonts.lines(of: layer), ["Ustad", "Bachal"], "flipped \(flipped), from \(top)")
        }
    }

    /// A font a PDF names is named as accessibility names it: its subset
    /// tag dropped, its weight axis read as the nearest weight.
    func testADrawnFontIsNamedAsAccessibilityNamesIt() {
        XCTAssertEqual(DrawnFonts.name("AAAAAB+.SFNS-Regular_wdth_opsz110000_GRAD_wght24E0000"), ".SFNS-Semibold")
        XCTAssertEqual(DrawnFonts.name("AAAAAB+.SFNS-Regular_wdth_opsz110000_GRAD_wght"), ".SFNS-Regular")
        XCTAssertEqual(DrawnFonts.name("AAAAAC+Georgia-Bold"), "Georgia-Bold")
    }

    /// An empty field's placeholder is laid on once, in
    /// `placeholderTextColor`, as the window server shows it: on one line
    /// or on a vertical axis, light or dark, and while the field is edited,
    /// one capture after another. Typed text stays far darker (lighter, on
    /// dark), so an empty field never looks filled.
    func testAMacCaptureDrawsAnEmptyFieldsPlaceholderOnceInItsColor() throws {
        for dark in [false, true] {
            let canvas = Canvas(Variant("mac", platform: "Mac", width: 600, height: 400, dark: dark), whole: false)
            defer { canvas.close() }
            canvas.place(NSHostingView(rootView: Form {
                TextField("Name", text: .constant(""), prompt: Text("Who it is for"))
                TextField("Note", text: .constant(""), prompt: Text("Size, color"), axis: .vertical)
                TextField("Shop", text: .constant("Typed"))
            }.formStyle(.grouped).frame(width: 600, height: 400)))
            let frame = try XCTUnwrap(canvas.window.contentView?.superview)
            func views(_ view: NSView) -> [NSView] { [view] + view.subviews.flatMap(views) }
            let fields = views(frame).compactMap { $0 as? NSTextField }.filter(\.isEditable)
            XCTAssertEqual(fields.map(\.stringValue), ["", "", "Typed"])
            /// Each field's background and its ink, the grey furthest from it.
            func drawn() throws -> [(background: Double, ink: Double)] {
                let path = out.appendingPathComponent("placeholder-\(dark).png")
                try Session.write(try canvas.png(opaque: true).png, to: path)
                let pixels = try Pixels(path.path)
                return try fields.map { field in
                    let shape = field.convert(field.bounds, to: frame)
                    // Greys alone: an edited field's caret is the accent's.
                    let gray = pixels.within(x: shape.minX, y: frame.bounds.height - shape.maxY, width: shape.width, height: shape.height)
                        .filter { max($0.red, $0.green, $0.blue) - min($0.red, $0.green, $0.blue) < 0.02 }.map(\.green)
                    let background = try XCTUnwrap(gray.first)
                    return (background, try XCTUnwrap(gray.max { abs($0 - background) < abs($1 - background) }))
                }
            }
            var color = NSColor.clear
            canvas.window.effectiveAppearance.performAsCurrentDrawingAppearance { color = NSColor.placeholderTextColor.usingColorSpace(.sRGB)! }
            for edited in [nil, fields[0]] {
                canvas.window.makeFirstResponder(edited)
                canvas.turn()
                _ = try drawn()
                let found = try drawn()
                for (name, field) in zip(["one line", "vertical"], found) {
                    let once = field.background * (1 - color.alphaComponent) + color.greenComponent * color.alphaComponent
                    XCTAssertEqual(field.ink, once, accuracy: 4 / 255, "dark \(dark), edited \(edited != nil), \(name) on \(field.background)")
                }
                XCTAssertTrue(dark ? found[2].ink > 0.8 : found[2].ink < 0.2, "dark \(dark): typed text \(found[2])")
            }
        }
    }

    /// A capture's picture and its elements are of one settled moment: words
    /// that slide on after the first frame are drawn and read where they come
    /// to rest. A screen that never rests is captured all the same.
    func testACapturesPictureAndItsElementsAreOfOneSettledMoment() throws {
        let module = try LoadedModule(
            describe: { Module<Moving>.describe() }, call: { Module<Moving>.call($0) },
            render: { Module<Moving>.render($0, $1) },
            free: { free($0) }, from: "Moving"
        )
        /// The words' frame as read, where they are drawn, and the seconds
        /// the capture took.
        func capture(_ scenario: String) throws -> (read: ClosedRange<Int>, drawn: ClosedRange<Int>, took: TimeInterval) {
            let session = try Session(id: scenario, prototype: "Moving", scenario: scenario, variant: Moving.variants[0],
                                      reply: module.ask(ModuleRequest(.start, scenario: scenario)))
            defer { session.close() }
            try session.draw(module)
            let start = Date()
            let (capture, png) = try session.capture(as: out.appendingPathComponent("\(scenario).png"), revision: "r", scale: 1)
            let took = Date().timeIntervalSince(start)
            let bitmap = try XCTUnwrap(NSBitmapImageRep(data: png))
            let black = (0..<bitmap.pixelsHigh).filter { y in
                bitmap.colorAt(x: 200, y: y).map { $0.alphaComponent > 0.9 && $0.redComponent + $0.greenComponent + $0.blueComponent < 0.3 } == true
            }
            let frame = try XCTUnwrap(capture.elements.first { $0.id == "words" }, "\(capture.elements)").frame
            return (Int(frame[1])...Int(frame[1] + frame[3]) - 1, try XCTUnwrap(black.first)...XCTUnwrap(black.last), took)
        }
        let arrived = try capture("arriving")
        XCTAssertEqual(arrived.drawn, arrived.read, "drawn where it is read")
        let turning = try capture("turning")
        XCTAssertEqual(turning.drawn, turning.read)
        XCTAssertEqual(arrived.read.lowerBound - turning.read.lowerBound, 200, "at rest, not on its way")
        XCTAssertLessThan(turning.took, Session.settleBound + 4, "the bound, and the frame under way at it")
    }

    /// A tinted spinner in a split view's detail is lighter than a dark
    /// window and darker than a light one, as in an app of that
    /// appearance: beside a session of the other, and once its session is
    /// switched to the other.
    func testAMacCaptureDrawsATintedSpinnerInItsWindowsAppearance() throws {
        let module = try LoadedModule(
            describe: { Module<Waiting>.describe() }, call: { Module<Waiting>.call($0) },
            render: { Module<Waiting>.render($0, $1) },
            free: { free($0) }, from: "Waiting"
        )
        let run = try XCTUnwrap(module.ask(ModuleRequest(.start, scenario: "waiting")).run)
        func draw(_ canvas: TideHost.Canvas, _ variant: Variant) throws {
            try canvas.draw(module, RenderRequest(run: run, presentation: Presentation(), variant: variant), fresh: false, of: "waiting")
        }
        /// The spinner's furthest grey from the window's, less the window's.
        func contrast(_ canvas: TideHost.Canvas) throws -> Double {
            let frame = try XCTUnwrap(canvas.window.contentView?.superview)
            func views(_ view: NSView) -> [NSView] { [view] + view.subviews.flatMap(views) }
            let spinner = try XCTUnwrap(views(frame).first { $0 is NSProgressIndicator })
            let shape = spinner.convert(spinner.bounds, to: frame)
            let path = out.appendingPathComponent("spinner.png")
            try Session.write(try canvas.png(opaque: true).png, to: path)
            let gray = try Pixels(path.path).within(x: shape.minX, y: frame.bounds.height - shape.maxY, width: shape.width, height: shape.height)
                .map { ($0.red + $0.green + $0.blue) / 3 }
            // Its corner, first, is the window: no spoke reaches it.
            return try XCTUnwrap(gray.map { $0 - gray[0] }.max { abs($0) < abs($1) })
        }
        let (light, dark) = (Waiting.variants[0], Waiting.variants[1])
        let (first, second) = (TideHost.Canvas(light, whole: false), TideHost.Canvas(dark, whole: false))
        defer { first.close(); second.close() }
        try draw(first, light)
        try draw(second, dark)
        XCTAssertLessThan(try contrast(first), -0.3, "light, beside a dark session")
        XCTAssertGreaterThan(try contrast(second), 0.3, "dark, beside a light session")
        first.show(dark)
        try draw(first, dark)
        second.show(light)
        try draw(second, light)
        XCTAssertGreaterThan(try contrast(first), 0.3, "switched to dark")
        XCTAssertLessThan(try contrast(second), -0.3, "switched to light")
    }

    /// A row's button is hit across the row where a click in the row selects
    /// it, as a List with a selection does; in a List without one, or beside
    /// another control in its row, at its own frame.
    func testAMacRowsButtonIsHitAcrossTheRowItsListSelects() throws {
        func row(_ id: String) -> some View {
            Button {} label: { Text(id) }.buttonStyle(.plain).accessibilityIdentifier(id).tag(id)
        }
        func found(_ list: some View) -> [Found] {
            let canvas = Canvas(Variant("mac", platform: "Mac", width: 800, height: 600), whole: false)
            defer { canvas.close() }
            canvas.place(NSHostingView(rootView: NavigationSplitView { list } detail: { Text("Body") }.frame(width: 800, height: 600)))
            canvas.turn()
            return canvas.found()
        }
        let selecting = found(List(selection: .constant("a")) {
            row("a")
            row("b")
            HStack { row("c"); row("d") }.tag("cd")
        })
        func named(_ id: String, _ among: [Found]) throws -> Found { try XCTUnwrap(among.first { $0.id == id }, "\(id): \(among)") }
        let (a, b) = try (named("a", selecting), named("b", selecting))
        for button in [a, b] {
            let hit = try XCTUnwrap(button.hit, "\(button)")
            XCTAssertLessThan(button.frame.height, 20)
            XCTAssertGreaterThan(hit.height, 20)
            XCTAssertTrue(hit.contains(button.frame), "\(hit) holds \(button.frame)")
        }
        XCTAssertEqual(try XCTUnwrap(a.hit).maxY, try XCTUnwrap(b.hit).minY, "row by row")
        for id in ["c", "d"] { XCTAssertNil(try named(id, selecting).hit, "two in a row") }
        let plain = found(List { row("a"); row("b") })
        XCTAssertNil(try named("a", plain).hit, "a click in the row does nothing")
    }

    /// A `.sheet` is drawn over the window it is presented from, as the
    /// Mac shows it, centered below the toolbar, and its elements are read
    /// with the window's, where it is drawn: never a capture of the
    /// presenting screen alone. SwiftUI makes the sheet a window of its own
    /// and never attaches it to a window not shown, which a host window
    /// never is (ADR 0007).
    func testAMacCaptureDrawsAPresentedSheetOverItsWindowAndReadsItsElements() throws {
        let canvas = Canvas(Variant("mac", platform: "Mac", width: 800, height: 600), whole: false)
        defer { canvas.close() }
        canvas.place(NSHostingView(rootView: Color.white.frame(width: 800, height: 600).sheet(isPresented: .constant(true)) {
            VStack(spacing: 0) {
                Color.red.frame(width: 400, height: 200)
                TextField("Name", text: .constant("Soup")).accessibilityIdentifier("sheet.name")
            }
            .frame(width: 400, height: 300)
        }))
        XCTAssertEqual(canvas.undrawn, [])
        let (png, _, _) = try canvas.png()
        let path = out.appendingPathComponent("sheet.png")
        try Session.write(png, to: path)
        let pixels = try Pixels(path.path)
        let red = pixels.within(x: 300, y: 50, width: 200, height: 50).filter { $0.red > 0.9 && $0.green < 0.3 && $0.blue < 0.3 }
        XCTAssertGreaterThan(red.count, 0, "the sheet is drawn at the top of the window, centered")
        XCTAssertTrue(pixels.within(x: 20, y: 300, width: 40, height: 40).allSatisfy { min($0.red, $0.green, $0.blue) > 0.9 },
                      "the window shows beside the sheet")
        let field = try XCTUnwrap(canvas.found().first { $0.id == "sheet.name" }, "\(canvas.found().map { "\($0.id ?? $0.role)" })")
        XCTAssertTrue(CGRect(x: 200, y: 0, width: 400, height: 300).contains(field.frame), "the field where the sheet is drawn: \(field.frame)")
        XCTAssertEqual(field.text, "Soup")
        let reading = try XCTUnwrap(canvas.readings().first { $0.id == "sheet.name" })
        XCTAssertEqual(reading.frame, field.frame)
        XCTAssertNotNil(canvas.editor(for: reading.element), "the sheet's field is edited through its window's field editor")
    }

    /// A `.sheet` is drawn in the variant's locale, as on a Mac set to it,
    /// though the app passes nothing into it: SwiftUI gives the window it
    /// makes for a sheet the process's locale, not the presenting view's,
    /// so the host gives that window's hosting view the variant's: its
    /// dates and the app's own catalog strings (`Text(_, bundle: .module)`,
    /// the due row's label) are the variant's language's. In turn, so a
    /// locale drawn first never stays.
    func testAMacSheetIsDrawnInTheVariantsLocale() throws {
        for (locale, month, label) in [("es", "enero", "Vence"), ("en", "January", "Due"), ("zh-Hans", "一月", "截止"), ("es", "enero", "Vence")] {
            let variant = Variant("mac-\(locale)", platform: "Mac", width: 1024, height: 720, locale: locale)
            let capture = try Captures.capture(host, "compose", store: variant, to: out.appendingPathComponent("\(locale).png").path)
            let due = try XCTUnwrap(capture.elements.first { $0.id == "compose.due" }, "\(capture.elements.map { $0.id })")
            XCTAssertEqual(due.text?.lowercased(), month.lowercased(), locale)
            let texts = capture.elements.compactMap(\.text)
            XCTAssertTrue(texts.contains(label), "\(locale): the due row's label, from the app's catalog, is \(label): \(texts)")
        }
    }

    /// A date is in the calendar of the variant's locale, as on a Mac set to
    /// it: a `Text` the app formats and a `DatePicker`, in the window and in
    /// its sheet. A calendar the app sets itself stays.
    func testAMacWindowsAndItsSheetsDatesAreInTheVariantsCalendar() throws {
        struct Dates: View {
            let id: String
            private let day = Date(timeIntervalSince1970: 1_796_774_400) // 2026-12-09
            var body: some View {
                Text(day, format: .dateTime.day().month().year()).accessibilityIdentifier("\(id).text")
                DatePicker("On", selection: .constant(day), displayedComponents: .date).accessibilityIdentifier("\(id).picker")
            }
        }
        for (locale, year) in [("th", "2569"), ("fa", "۱۴۰۵"), ("en", "2026"), ("th", "2569")] {
            let variant = Variant("mac-\(locale)", platform: "Mac", width: 800, height: 600, locale: locale)
            let canvas = Canvas(variant, whole: false)
            defer { canvas.close() }
            canvas.place(NSHostingView(rootView: VStack {
                Dates(id: "window")
                Dates(id: "own").environment(\.calendar, Calendar(identifier: .hebrew))
            }
            .sheet(isPresented: .constant(true)) { VStack { Dates(id: "sheet") }.frame(width: 400, height: 300) }
            .environment(\.timeZone, .gmt)
            .variant(variant)))
            let found = canvas.found()
            func said(_ id: String) throws -> String {
                let one = try XCTUnwrap(found.first { $0.id == id }, "\(id): \(found.map { $0.id ?? $0.role })")
                return try XCTUnwrap(one.role == "picker" ? one.value : one.text, "\(one)")
            }
            for id in ["window.text", "window.picker", "sheet.text", "sheet.picker"] {
                let date = try said(id)
                XCTAssertTrue(date.contains(year), "\(locale) \(id): \(date)")
            }
            for id in ["own.text", "own.picker"] {
                let own = try said(id)
                XCTAssertTrue(["5787", "۵۷۸۷"].contains { own.contains($0) }, "\(locale) \(id): \(own)")
            }
        }
    }

    /// An Arabic variant is drawn as on a Mac set to Arabic: the sidebar,
    /// the list's rows, the toolbar's items and title and a sheet's rows and
    /// buttons are each where the English variant has them, mirrored. The
    /// English one, opened first and drawn again after it, stays as it was:
    /// neither session's direction reaches the other.
    func testAnArabicMacWindowItsToolbarAndItsSheetAreTheEnglishOnesMirrored() throws {
        func open(_ scenario: String, _ locale: String) throws {
            var open = HostCommand(.open, session: locale, scenario: scenario, finished: true)
            open.store = Variant("mac-\(locale)", platform: "Mac", width: 1024, height: 720, locale: locale)
            ok(open)
        }
        func elements(_ session: String, _ scenario: String) throws -> (capture: Capture, elements: [Element]) {
            let path = out.appendingPathComponent("\(scenario)-\(session)-\(UUID().uuidString).png").path
            let capture = try XCTUnwrap(ok(HostCommand(.capture, session: session, path: path)).capture)
            return (capture, capture.elements)
        }
        for (scenario, ids) in [("list-sidebar", ["sidebar", "tasks.draft", "tasks.add", "task-report", "Settings"]),
                                ("compose", ["tasks.draft", "tasks.add", "task-report", "Settings", "New Task", "Due", "Cancel", "Done"])] {
            try open(scenario, "en")
            let before = try elements("en", scenario)
            try open(scenario, "ar")
            let arabic = try elements("ar", scenario), english = try elements("en", scenario)
            XCTAssertEqual(english.capture.sha256, before.capture.sha256, "\(scenario): English after Arabic")
            XCTAssertEqual([english.capture.rightToLeft, arabic.capture.rightToLeft], [false, true], scenario)
            for id in ids {
                func frame(_ elements: [Element]) throws -> [Double] {
                    try XCTUnwrap(elements.first { [$0.id, $0.label].contains(id) }, "\(id): \(elements.map(\.id))").frame
                }
                let en = try frame(english.elements), ar = try frame(arabic.elements)
                // Its text is a point wider in Arabic's font metrics.
                XCTAssertEqual(ar[0] + ar[2], 1024 - en[0], accuracy: 1.5, "\(scenario) \(id): \(ar) against \(en)")
                XCTAssertEqual(ar[2], en[2], accuracy: 1.5, "\(scenario) \(id)")
            }
            for session in ["en", "ar"] { ok(HostCommand(.close, session: session)) }
        }
    }

    /// A Mac app started with `-AppleLanguages` alone runs left to right in
    /// any language: a right-to-left capture says what turns it.
    func testARightToLeftMacCaptureSaysWhatTurnsTheAppsWindow() {
        let said = ["ur", "ar", "en"].map { locale in
            Canvas.approximations(of: Variant("mac-\(locale)", platform: "Mac", width: 800, height: 600, locale: locale))
                .contains { $0.contains("-AppleTextDirection YES") }
        }
        XCTAssertEqual(said, [true, true, false])
    }

    /// The window's title, drawn by AppKit, and a field's text, Arabic or
    /// not, start at the right in an Arabic variant, at the left in an
    /// English one.
    func testAnArabicMacTitleAndFieldsTextStartAtTheRight() throws {
        for locale in ["ar", "en"] {
            let variant = Variant("mac-\(locale)", platform: "Mac", width: 800, height: 600, locale: locale)
            let canvas = Canvas(variant, whole: false)
            defer { canvas.close() }
            canvas.place(NSHostingView(rootView: NavigationStack {
                VStack {
                    ForEach(["Soup", "نبات"], id: \.self) { text in
                        TextField("", text: .constant(text)).textFieldStyle(.plain).accessibilityIdentifier(text)
                    }
                    Spacer()
                }
                .navigationTitle("Tasks")
                .toolbar { Button("Settings") {} }
            }
            .variant(variant)))
            let path = out.appendingPathComponent("fields-\(locale).png")
            try FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)
            try canvas.png(opaque: true).png.write(to: path)
            let pixels = try Pixels(path.path)
            let found = canvas.found()
            for id in ["Soup", "نبات", "navigation-title"] {
                let frame = try XCTUnwrap(found.first { $0.id == id }, "\(found.map { $0.id ?? $0.role })").frame
                func inked(_ x: Double) -> Bool {
                    pixels.within(x: x, y: frame.minY + 2, width: 100, height: frame.height - 4).contains { $0.red < 0.5 }
                }
                XCTAssertEqual([inked(frame.minX), inked(frame.maxX - 100)], locale == "ar" ? [false, true] : [true, false], "\(locale) \(id): \(frame)")
            }
        }
    }

    /// The window's title and a field's prompt, which AppKit draws, are in
    /// the face an app running in the variant's language has: Nastaliq in
    /// Urdu, the Arabic system face in Arabic, also once drawn again.
    func testAMacTitleAndAPromptAreInTheFaceOfTheVariantsLanguage() throws {
        for (locale, nastaliq) in [("ur", true), ("ar", false), ("ur", true)] {
            let variant = Variant("mac-\(locale)", platform: "Mac", width: 800, height: 600, locale: locale)
            let canvas = Canvas(variant, whole: false)
            defer { canvas.close() }
            canvas.place(NSHostingView(rootView: NavigationStack {
                TextField("", text: .constant(""), prompt: Text(verbatim: "باورچی خانہ"))
                    .navigationTitle(Text(verbatim: "دیکھ بھال"))
                    .toolbar { Button("Settings") {} }
            }
            .variant(variant)))
            for _ in 0..<2 {
                let fields = Canvas.views(in: try XCTUnwrap(canvas.window.contentView?.superview)).compactMap { $0 as? NSTextField }
                for text in ["دیکھ بھال", "باورچی خانہ"] {
                    let field = try XCTUnwrap(fields.first { [$0.stringValue, $0.placeholderString].contains(text) }, "\(fields)")
                    let face = CTFontCopyPostScriptName(CTFontCreateForString(try XCTUnwrap(field.font), text as CFString, CFRange(location: 0, length: 4))) as String
                    XCTAssertEqual(face.contains("Nastaliq"), nastaliq, "\(locale) \(text): \(face)")
                }
                canvas.turn()
            }
        }
    }

    /// The window's title is drawn whole, from its tallest stroke to its
    /// lowest dot, as an app running in the variant's language draws it: at
    /// Latin's line پاسپورٹ lost its first letter's last dot, and read
    /// یاسپورٹ. One the app itself cuts, Burmese in an English app, is cut
    /// in the capture too, and says so, as one is whose accents stack past
    /// the line's top.
    func testAMacTitleIsDrawnInItsLanguagesLineAndSaysWhereThatCutsIt() throws {
        let urdu = "پاسپورٹ کی تجدید کریں", burmese = "နိုင်ငံကူးလက်မှတ်", stacked = "E" + String(repeating: "\u{302}", count: 4)
        for (locale, title, height, cut) in [
            ("ur", urdu, 25.0, nil), ("my", burmese, 25, nil), ("en", burmese, 19, "bottom"), ("en", stacked, 19, "top"), ("en", "Renew the passport", 19, nil), ("ar", "تجديد جواز السفر", 20, nil),
        ] as [(String, String, Double, String?)] {
            let drawn = try windowTitle(title, in: locale)
            XCTAssertEqual(drawn.line, height, "\(locale) \(title)")
            XCTAssertEqual(drawn.ink.height > drawn.glyphs.height - 1, cut == nil, "\(locale) \(title): \(drawn)")
            XCTAssertEqual(drawn.read.cut, cut, "\(locale) \(title)")
            XCTAssertEqual(drawn.read.truncated, cut != nil, "\(locale) \(title)")
        }
    }

    /// AppKit clips a title at the end of its line. Right to left, the
    /// stroke of a first گ that rises past it is cut and گیا reads لیا, in
    /// a running app as in the capture (a probe, macOS 27.3), which says so;
    /// an en space before the letter gives the stroke its room. One too
    /// long for its bar is ended in an ellipsis: truncated, cut at no edge.
    func testAMacTitleWhoseFirstStrokePassesItsLinesEndIsCutThere() throws {
        for (title, cut) in [("گیا کام", "right"), ("\u{2002}گیا کام", nil)] as [(String, String?)] {
            let drawn = try windowTitle(title, in: "ur")
            XCTAssertEqual(drawn.ink.width > drawn.glyphs.width - 1, cut == nil, "\(title): \(drawn)")
            XCTAssertEqual(drawn.read.cut, cut, title)
            XCTAssertEqual(drawn.read.truncated, cut != nil, title)
        }
        for (locale, words) in [("en", "Renew it"), ("ar", "تجديد جواز"), ("ur", "گیا کام"), ("ur", "Renew it")] {
            let long = try windowTitle(Array(repeating: words, count: 40).joined(separator: " "), in: locale).read
            XCTAssertNil(long.cut, "\(locale) \(words): ended in an ellipsis")
            XCTAssertTrue(long.truncated, "\(locale) \(words): \(long)")
        }
    }

    /// `title` as a Mac window's in `locale`: the height of its line, the
    /// size of the ink drawn, the bounds of its glyphs and its element.
    private func windowTitle(_ title: String, in locale: String) throws -> (line: Double, ink: CGSize, glyphs: CGRect, read: Element) {
        let variant = Variant("mac-\(locale)", platform: "Mac", width: 800, height: 600, locale: locale)
        let canvas = Canvas(variant, whole: false)
        defer { canvas.close() }
        canvas.place(NSHostingView(rootView: Color.clear.navigationTitle(Text(verbatim: title)).toolbar { Button("Settings") {} }.variant(variant)))
        let frame = try XCTUnwrap(canvas.window.contentView?.superview)
        let field = try XCTUnwrap(Canvas.views(in: frame).compactMap { $0 as? NSTextField }.first { $0.stringValue == title })
        let png = try canvas.png(opaque: true).png, path = out.appendingPathComponent("title.png")
        try FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)
        try png.write(to: path)
        // As far past the field's sides as a letter's stroke reaches.
        let pixels = try Pixels(path.path), room = field.convert(field.bounds, to: frame).insetBy(dx: -8, dy: 0)
        func inked(_ x: Double, _ y: Double, _ width: Double, _ height: Double) -> Bool {
            pixels.within(x: x, y: y, width: width, height: height).contains { $0.red < 0.7 }
        }
        let rows = stride(from: 0.0, to: 52, by: 0.5).filter { inked(room.minX, $0, room.width, 0.5) }
        let columns = stride(from: room.minX, to: room.maxX, by: 0.5).filter { inked($0, 0, 0.5, 52) }
        let ink = CGSize(width: try XCTUnwrap(columns.last) - XCTUnwrap(columns.first) + 0.5, height: try XCTUnwrap(rows.last) - XCTUnwrap(rows.first) + 0.5)
        let line = CTLineCreateWithAttributedString(NSAttributedString(string: title, attributes: [.font: try XCTUnwrap(field.font)]))
        let read = try XCTUnwrap(Evidence.elements(canvas.found(), png: png, scale: 2, window: canvas.size, drawings: canvas.drawings).first { $0.id == "navigation-title" })
        return (field.frame.height, ink, CTLineGetBoundsWithOptions(line, .useGlyphPathBounds), read)
    }

    /// AppKit's own words are in the language of the variant drawn,
    /// whichever was drawn before it; a bundle of the app's answers as ever.
    func testAMacWindowsSystemWordsAreInTheVariantsLanguage() throws {
        let app = try catalog()
        let own = app.localizedString(forKey: "Cancel", value: nil, table: nil)
        for (locale, cancel) in [("es_ES", "Cancelar"), ("ar", "إلغاء"), ("en", "Cancel"), ("es_ES", "Cancelar")] {
            let canvas = Canvas(Variant("mac-\(locale)", platform: "Mac", width: 800, height: 600, locale: locale), whole: false)
            defer { canvas.close() }
            XCTAssertEqual(Bundle(for: NSView.self).localizedString(forKey: "Cancel", value: nil, table: "Common"), cancel, locale)
            XCTAssertEqual(app.localizedString(forKey: "Cancel", value: nil, table: nil), own, locale)
        }
    }

    /// A capture says what of its language it does not draw: nothing in the
    /// host's own, the typeface too where the language has its own.
    func testACaptureNamesWhatStaysInTheHostsLanguage() throws {
        func said(_ locale: String) -> [String] { AppLanguage.approximations(of: Locale(identifier: locale)) }
        let host = try XCTUnwrap(Locale.preferredLanguages.first)
        XCTAssertEqual(said(host), [])
        XCTAssertEqual(AppLanguage.hasFaceOfItsOwn(Locale(identifier: "ar")), false)
        XCTAssertEqual(["ar", "ur"].map { said($0).filter { $0.contains("typeface") }.count }, [0, 1])
        XCTAssertEqual(said("ur").filter { $0.contains("accessibility name") }.count, 1)
        XCTAssertEqual(["ar", "hi", "km", "vi", "he", "ru", "zh-Hans", "ja"].map { said($0).filter { $0.contains("the line of the host's language") }.count }, [1, 1, 1, 1, 0, 0, 0, 0])
        XCTAssertEqual(said("sr").filter { $0.contains("AxisValueLabel(format:)") }.count, 1, "a chart's axis formats in the process's locale")
    }

    /// A session given its variant whole answers, in memory, the frame
    /// `captures` writes of that variant: what the WebDriver endpoint shows
    /// of a project's own variants is what its captures manifest names.
    func testAShotOfAVariantGivenWholeIsItsCapturesFrame() throws {
        let variant = Variant("mac-dark-es-large", platform: "Mac", width: 1280, height: 800, dark: true, locale: "es")
        let capture = try Captures.capture(host, "list-loaded", store: variant, to: out.appendingPathComponent("whole.png").path)
        var open = HostCommand(.open, session: "whole", scenario: "list-loaded", finished: true)
        open.store = variant
        ok(open)
        defer { ok(HostCommand(.close, session: "whole")) }
        let shot = try XCTUnwrap(ok(HostCommand(.shot, session: "whole")).png.flatMap { Data(base64Encoded: $0) })
        XCTAssertEqual(shot, try Data(contentsOf: URL(fileURLWithPath: capture.path)))
    }

    /// A bundle whose catalog says "Cancel" in four languages.
    private func catalog() throws -> Bundle {
        let strings = out.appendingPathComponent("Strings.bundle")
        for (language, cancel) in [("en", "Cancel"), ("es", "Cancelar"), ("zh-Hans", "取消"), ("ko", "취소")] {
            let lproj = strings.appendingPathComponent("\(language).lproj")
            try FileManager.default.createDirectory(at: lproj, withIntermediateDirectories: true)
            try "\"Cancel\" = \"\(cancel)\";\n".write(to: lproj.appendingPathComponent("Localizable.strings"), atomically: true, encoding: .utf8)
        }
        return try XCTUnwrap(Bundle(url: strings))
    }

    /// A sheet's catalog strings are the variant's language's, and so are
    /// the window's under it, its title among them: the host leaves the
    /// process's locale as it is: making it the variant's drew
    /// a zh-Hans window's catalog strings in English (macOS 27.2).
    func testAMacSheetsCatalogStringsAreTheVariantsLanguageAndTheWindowsStayIt() throws {
        let bundle = try catalog()
        for (locale, cancel) in [("es_ES", "Cancelar"), ("zh-Hans", "取消")] {
            let variant = Variant("mac-\(locale)", platform: "Mac", width: 800, height: 600, locale: locale)
            let canvas = Canvas(variant, whole: false)
            defer { canvas.close() }
            canvas.place(NSHostingView(rootView: NavigationStack {
                Text("Cancel", bundle: bundle).accessibilityIdentifier("window.cancel")
                    .navigationTitle(Text("Cancel", bundle: bundle))
                    .toolbar { Button("Settings") {} }
            }
            .sheet(isPresented: .constant(true)) {
                Text("Cancel", bundle: bundle).accessibilityIdentifier("sheet.cancel").frame(width: 400, height: 300)
            }
            .variant(variant)))
            let found = canvas.found()
            XCTAssertEqual(["window.cancel", "navigation-title", "sheet.cancel"].map { id in found.first { $0.id == id }.flatMap { $0.text ?? $0.label } }, [cancel, cancel, cancel],
                           "\(locale): \(found.map { "\($0.id ?? $0.role)" })")
        }
    }

    /// A Mac sideways scroll leaves out what its content reaches past the
    /// clip, and its insets with it: a row 1000 pt wide in a view 200 pt
    /// wide, 20 pt inset at its trailing end, scrolled 100 pt, leaves 100 pt
    /// left of it and 720 pt right.
    func testAMacSidewaysScrollLeavesOutItsContentAndItsInsetsPastTheEdge() {
        let canvas = Canvas(Variant("mac", platform: "Mac", width: 400, height: 300), whole: false)
        defer { canvas.close() }
        let root = NSView(frame: NSRect(x: 0, y: 0, width: 400, height: 300))
        let scroll = NSScrollView(frame: NSRect(x: 100, y: 100, width: 200, height: 100))
        scroll.automaticallyAdjustsContentInsets = false
        scroll.contentInsets = NSEdgeInsets(top: 0, left: 0, bottom: 0, right: 20)
        scroll.documentView = NSView(frame: NSRect(x: 0, y: 0, width: 1000, height: 100))
        root.addSubview(scroll)
        canvas.place(root)
        scroll.contentView.scroll(to: NSPoint(x: 100, y: 0))
        XCTAssertEqual(canvas.left.map { [$0.left, $0.right] }, [[100, 720]], "\(canvas.left)")
    }

    /// A stack a button's words widen past the window is no sideways scroll
    /// of the scroll view it is in, which scrolls down alone; a row in it
    /// that scrolls sideways is, and says where it stands.
    func testAStackWiderThanTheWindowIsNoSidewaysScrollAndARowInItIs() throws {
        Accessibility.enable()
        let canvas = Canvas(Variant("mac", platform: "Mac", width: 400, height: 300), whole: false)
        defer { canvas.close() }
        canvas.place(NSHostingView(rootView: ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                Button { } label: { Color.gray.frame(width: 600, height: 40) }.buttonStyle(.plain).accessibilityLabel("Wide").accessibilityIdentifier("wide")
                ScrollView(.horizontal) {
                    HStack { ForEach(0..<9, id: \.self) { i in Text(verbatim: "Page \(i)").frame(width: 120, height: 80) } }
                }
                .frame(width: 400)
                Color.clear.frame(height: 900)
            }
        }))
        for _ in 0..<5 { canvas.turn() }
        let wide = try XCTUnwrap(canvas.found().first { $0.id == "wide" }).frame
        XCTAssertEqual(wide.width, 600, "\(wide)")
        let sideways = try XCTUnwrap(Beyond.sideways(canvas.left), "\(canvas.left)")
        XCTAssertEqual(sideways.count, 1, "\(sideways)")
        XCTAssertEqual(sideways[0][1], Int(wide.maxY.rounded()), "under the button: \(sideways), \(wide)")
        XCTAssertEqual(sideways[0][2], 400)
    }

    /// A split view lays its content pane under an inspector's column and a
    /// sidebar's, and a sideways scroll view in it runs on under them: what
    /// lies wholly there is past the frame and no element of it, whether the
    /// scroll view clips or not (a 2026-12-22 QA trial: seven cords under
    /// the inspector, read in the row of its Form's header). What the
    /// column cuts short stays, as does what shows in the app's own content
    /// margin.
    func testAMacsSidewaysScrollGivesNoElementUnderAColumn() throws {
        Accessibility.enable()
        let cords = ScrollView(.horizontal) {
            HStack(spacing: 48) {
                ForEach(0..<21, id: \.self) { i in Button("Cord \(i)") {}.accessibilityIdentifier("cord-\(i)") }
            }
        }
        let form = Form { Section { Text(verbatim: "Row") } header: { Text(verbatim: "Note") } }.formStyle(.grouped)
        func inspected(_ content: some View) -> AnyView {
            AnyView(NavigationStack { content.inspector(isPresented: .constant(true)) { form.inspectorColumnWidth(360) } })
        }
        let split = AnyView(NavigationSplitView {
            List { Text(verbatim: "Side") }.navigationSplitViewColumnWidth(240)
        } detail: { cords })
        let shown: [(String, AnyView, scrolled: Double, room: ClosedRange<CGFloat>)] = [
            ("clipped", inspected(cords.clipped()), 0, 0...740),
            ("unclipped", inspected(cords.scrollClipDisabled().clipped()), 0, 0...740),
            ("margins", inspected(cords.contentMargins(.horizontal, 40)), 100, 0...740),
            ("sidebar", split, 300, 240...1100),
        ]
        for (name, view, scrolled, room) in shown {
            let canvas = Canvas(Variant("mac", platform: "Mac", width: 1100, height: 680), whole: false)
            defer { canvas.close() }
            canvas.place(NSHostingView(rootView: view))
            for _ in 0..<5 { canvas.turn() }
            if scrolled > 0 {
                let cord = try XCTUnwrap(canvas.found().first { $0.id == "cord-5" }, name).frame
                XCTAssertTrue(canvas.scroll(x: cord.midX, y: cord.midY, dx: scrolled, dy: 0), name)
                for _ in 0..<5 { canvas.turn() }
            }
            let found = canvas.found()
            let laid = found.filter { $0.id?.hasPrefix("cord-") == true }
            XCTAssertEqual(laid.count, 21, name)
            let inRoom = laid.filter { $0.frame.maxX > room.lowerBound && $0.frame.minX < room.upperBound }.compactMap(\.id)
            let under = laid.filter { $0.frame.minX < 1100 && $0.frame.maxX > 0 }.compactMap(\.id).filter { !inRoom.contains($0) }
            XCTAssertFalse(under.isEmpty, "\(name): none lies under the column: \(laid.map(\.frame))")
            let elements = Evidence.elements(found, png: try canvas.png(opaque: true).png, scale: 2, window: canvas.size)
            XCTAssertEqual(elements.map(\.id).filter { $0.hasPrefix("cord-") }, inRoom, name)
            let past = Evidence.past(found, window: canvas.size)
            XCTAssertTrue(Set(under).isSubset(of: past), "\(name): \(under) in \(past)")
            if name != "sidebar" {
                XCTAssertTrue(elements.contains { $0.text == "Note" } && elements.contains { $0.text == "Row" }, "\(name): the inspector's own")
            }
        }
    }

    /// A whole Mac window is drawn again shorter by the toolbar it measured,
    /// and the thread it draws is laid out at that height from the start, as
    /// a window opened at it is: one opened at its foot
    /// (`defaultScrollAnchor(.bottom)`) shows its foot, and is read where it
    /// is drawn, each grey caption 8 pt under a filled bubble in its own
    /// grey and each bubble's words in white. Redrawn in the view the taller
    /// window laid out, AppKit kept that one's scroll offset, 52 pt short of
    /// the foot, while the elements were read at the foot (a 2026-12-19 QA
    /// trial: an italic "Not asked yet" read in its bubble's #A8452A).
    func testAThreadOpenedAtItsFootIsReadWhereAWholeMacWindowDrawsIt() throws {
        let module = try LoadedModule(describe: describeTitled, call: { _ in strdup("{}")! }, render: renderThread, free: { free($0) }, from: "thread")
        let variant = Variant("mac", platform: "Mac", width: 880, height: 560, dark: true)
        let canvas = Canvas(variant, whole: true)
        defer { canvas.close() }
        canvas.show(variant)
        try canvas.draw(module, RenderRequest(run: .null, presentation: Presentation(), variant: variant), fresh: true, of: "thread")
        XCTAssertEqual(canvas.left.map(\.below), [0], "the thread's foot is shown: \(canvas.left)")
        let drawn = Evidence.elements(canvas.found(), png: try canvas.png().png, scale: 2, window: canvas.size, drawings: canvas.drawings)
        func contrast(_ element: Element) -> Double {
            func rgb(_ hex: String?) -> UInt32 { UInt32((hex ?? "").dropFirst(), radix: 16) ?? 0 }
            return TideHost.Pixels.contrast(rgb(element.foreground), rgb(element.background))
        }
        let captions = drawn.filter { $0.label == "Not asked yet" && $0.foreground != nil }
        let bubbles = drawn.filter { $0.role == "button" && $0.label?.hasPrefix("What did you cook") == true && $0.foreground != nil }
        XCTAssertGreaterThan(captions.count, 1, "\(drawn)")
        XCTAssertGreaterThan(bubbles.count, 1, "\(drawn)")
        for caption in captions {
            let rgb = try XCTUnwrap(caption.foreground.flatMap { UInt32($0.dropFirst(), radix: 16) })
            XCTAssertLessThan(TideHost.Pixels.chroma(rgb), 0.1, "a grey, not the bubble's accent: \(caption)")
            XCTAssertGreaterThan(contrast(caption), 4.5, "\(caption)")
        }
        for bubble in bubbles { XCTAssertGreaterThan(contrast(bubble), 4.5, "\(bubble)") }
    }

    /// A session turned to a variant in another language has its window's
    /// title in that one, read and drawn, as its content is; drawn again in
    /// the same one, it keeps its view.
    func testAMacWindowsTitleFollowsItsSessionToAnotherLanguage() throws {
        titled = try catalog()
        let module = try LoadedModule(describe: describeTitled, call: { _ in strdup("{}")! }, render: renderTitled, free: { free($0) }, from: "titled")
        let variants = ["en", "es_ES", "ko", "zh-Hans", "en", "en"].map { Variant("mac-\($0)", platform: "Mac", width: 800, height: 600, locale: $0) }
        let canvas = Canvas(variants[0], whole: false)
        defer { canvas.close() }
        var views: [NSView?] = [], drawn: [Data] = []
        let titles = try variants.map { variant in
            canvas.show(variant)
            try canvas.draw(module, RenderRequest(run: .null, presentation: Presentation(), variant: variant), fresh: false, of: "titled")
            views.append(canvas.window.contentView)
            drawn.append(try canvas.png(Rect(x: 0, y: 0, width: 400, height: 50), opaque: true).png)
            return canvas.found().first { $0.id == "navigation-title" }?.text
        }
        XCTAssertEqual(titles, ["Cancel", "Cancelar", "취소", "取消", "Cancel", "Cancel"])
        XCTAssertEqual(Set(drawn).count, 4, "each language's title bar is drawn in its own words")
        XCTAssertEqual(drawn[0], drawn[4])
        XCTAssertTrue(views[4] === views[5])
    }

    /// A sheet's default button, `.borderedProminent` or the default action
    /// alone, is drawn filled with the accent, as a sheet of a focused
    /// window shows it on the Mac, and read `prominent`; its Cancel beside
    /// it is not (ADR 0021). SwiftUI makes the sheet's window, which
    /// draws inactive unless the host makes it answer as the key window.
    func testAMacCaptureFillsASheetsDefaultButtonWithTheAccent() throws {
        for (dark, styled) in [(false, true), (true, true), (false, false)] {
            let canvas = Canvas(Variant("mac", platform: "Mac", width: 800, height: 600, dark: dark), whole: false)
            defer { canvas.close() }
            canvas.place(NSHostingView(rootView: Color.gray.frame(width: 800, height: 600).sheet(isPresented: .constant(true)) {
                Form { TextField("Name", text: .constant("Read")) }
                    .formStyle(.grouped)
                    .frame(width: 440)
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) { Button("Cancel") {} }
                        ToolbarItem(placement: .confirmationAction) {
                            if styled {
                                Button("Add") {}.buttonStyle(.borderedProminent).keyboardShortcut(.defaultAction)
                            } else {
                                Button("Add") {}.keyboardShortcut(.defaultAction)
                            }
                        }
                    }
            }))
            let found = canvas.found()
            let (png, _, _) = try canvas.png(opaque: true)
            let path = out.appendingPathComponent("sheet-default-\(dark)-\(styled).png")
            try Session.write(png, to: path)
            let elements = Evidence.elements(found, png: png, scale: 2, window: canvas.size)
            func button(_ label: String) throws -> Element {
                try XCTUnwrap(elements.first { $0.role == "button" && $0.label == label }, "\(elements.map { $0.label ?? $0.role })")
            }
            let (add, cancel) = try (button("Add"), button("Cancel"))
            let at = "dark \(dark), .borderedProminent \(styled)"
            XCTAssertTrue(add.prominent, "\(at): Add at \(add.frame) is drawn plain, as Cancel")
            XCTAssertFalse(cancel.prominent, "\(at): Cancel at \(cancel.frame) is drawn prominent")
            let f = add.frame
            let inside = try Pixels(path.path).within(x: f[0] + 3, y: f[1] + 3, width: f[2] - 6, height: f[3] - 6)
            let accent = inside.filter { $0.blue - $0.red > 0.4 }.count
            XCTAssertGreaterThan(Double(accent) / Double(max(1, inside.count)), 0.5, "\(at): Add at \(f) is filled with the accent")
        }
    }

    /// What is presented over the window that the host does not draw (an
    /// alert) is named, so the capture that leaves it out fails its
    /// scenario rather than standing for it.
    func testAMacCaptureNamesAnAlertItDoesNotDraw() throws {
        let canvas = Canvas(Variant("mac", platform: "Mac", width: 800, height: 600), whole: false)
        defer { canvas.close() }
        canvas.place(NSHostingView(rootView: Color.white.frame(width: 800, height: 600).alert("Delete?", isPresented: .constant(true)) {
            Button("Delete", role: .destructive) {}
        }))
        XCTAssertEqual(canvas.undrawn, ["an alert"])
    }

    /// A stock Mac control's parts are read as its own, named as VoiceOver
    /// names them: a Stepper's arrows and a scroller's parts marked `part`
    /// with their control's name, a Picker or a TextField by the label
    /// titling it, and a toolbar item framed by its control, never by the
    /// slot its viewer lays out (52 pt tall in a 52 pt toolbar, on macOS
    /// 27.2). Scroll bars are shown always, as with a mouse attached, so the
    /// sidebar's list draws its scroller.
    func testAMacStockControlsPartsAreItsOwnAndAToolbarItemIsItsControlsSize() throws {
        UserDefaults.standard.set("Always", forKey: "AppleShowScrollBars")
        defer { UserDefaults.standard.removeObject(forKey: "AppleShowScrollBars") }
        let canvas = Canvas(Variant("mac", platform: "Mac", width: 900, height: 500), whole: false)
        defer { canvas.close() }
        canvas.place(NSHostingView(rootView: NavigationSplitView {
            List(selection: .constant("r0")) {
                ForEach(0..<60) { Text("Recipe \($0)").tag("r\($0)") }
            }
        } detail: {
            Form {
                Stepper("Servings: 4", value: .constant(4), in: 1...12)
                Picker("Category", selection: .constant("a")) { Text("Soup").tag("a"); Text("Bread").tag("b") }
                Picker(selection: .constant("a")) { Text("Soup").tag("a") } label: { Text("Kind") }
                TextField(text: .constant("Leek soup")) { Text("Title") }
                TextField("Notes", text: .constant(""))
            }
            .toolbar { ToolbarItem { Button {} label: { Label("Add", systemImage: "plus") } } }
        }))
        let found = canvas.found()
        let controls = found.filter { ["button", "picker", "text_field"].contains($0.role) && $0.frame.width > 0 && $0.frame.height > 0 }
        XCTAssertEqual(controls.filter { ($0.label ?? "").isEmpty }.map { "\($0.role) \($0.frame)" }, [], "every control named")
        let parts = controls.filter(\.part)
        XCTAssertEqual(parts.filter { $0.label == "Servings: 4" }.count, 2, "the stepper's arrows: \(parts)")
        XCTAssertTrue(parts.contains { $0.label != "Servings: 4" }, "the scroller's parts: \(parts)")
        XCTAssertEqual(controls.filter { $0.role == "picker" }.map(\.label), ["Category", "Kind"])
        XCTAssertEqual(controls.filter { $0.role == "text_field" }.map(\.label), ["Title", "Notes"])
        XCTAssertEqual(controls.filter { !$0.part && $0.role == "button" }.map(\.label), ["Hide Sidebar", "Add"])
        let add = try XCTUnwrap(controls.first { $0.label == "Add" })
        let bar = try XCTUnwrap(found.first { $0.role == "toolbar" })
        XCTAssertLessThan(add.frame.height, 44, "the toolbar's control, not its slot: \(add.frame) in \(bar.frame)")
        XCTAssertTrue(bar.frame.contains(add.frame), "\(add.frame) in \(bar.frame)")
    }

    /// A field whose name is hidden is named once, as VoiceOver reads it, by
    /// the form `help screens` gives: no title, its name its
    /// `.accessibilityLabel`. The host reads the accessibility tree and joins
    /// nothing: in a `Form` SwiftUI itself joins a title `.labelsHidden()`
    /// hides to the label, though not outside one (macOS 27.3).
    func testAMacFieldWhoseNameIsHiddenIsReadAsVoiceOverReadsIt() throws {
        Accessibility.enable()
        let canvas = Canvas(Variant("mac", platform: "Mac", width: 600, height: 900), whole: false)
        defer { canvas.close() }
        func field(_ id: String, titled title: String?) -> some View {
            TextField(text: .constant("Rain"), prompt: Text("How was it?"), axis: .vertical) { if let title { Text(title) } }
                .labelsHidden().accessibilityLabel(Text("Line")).lineLimit(2...).accessibilityIdentifier(id)
        }
        canvas.place(NSHostingView(rootView: VStack {
            Form { field("form-untitled", titled: nil); field("form-titled", titled: "Title") }.formStyle(.grouped)
            field("untitled", titled: nil)
            field("titled", titled: "Title")
        }))
        for _ in 0..<5 { canvas.turn() }
        let named = Dictionary(canvas.found().compactMap { found in found.id.map { ($0, found.label) } }, uniquingKeysWith: { first, _ in first })
        let tree = Accessibility.identified(under: canvas.window).filter { named.keys.contains($0.id) }
        XCTAssertEqual(tree.count, 4, "\(named)")
        for (id, element) in tree {
            let read = (element as AnyObject as? NSAccessibilityProtocol)?.accessibilityLabel()
            XCTAssertEqual(named[id], read, id)
        }
        XCTAssertEqual(named, ["form-untitled": "Line", "form-titled": "Title, Line", "untitled": "Line", "titled": "Line"])
    }

    /// A Mac toolbar's `Menu` is read with the words of its label, or those
    /// `.accessibilityLabel` gives it: AppKit says them as an attributed
    /// title (macOS 27.3). One of a symbol alone has the symbol's name; one
    /// of a picture alone has none, which the `label` rule reports.
    func testAMacToolbarMenuIsNamedByItsLabelsWordsAndOneWithNoneIsNot() throws {
        let canvas = Canvas(Variant("mac", platform: "Mac", width: 900, height: 500), whole: false)
        defer { canvas.close() }
        let picture = Image(size: CGSize(width: 16, height: 16)) { $0.fill(Path(CGRect(x: 2, y: 2, width: 12, height: 12)), with: .foreground) }
        canvas.place(NSHostingView(rootView: Text("Body").frame(width: 900, height: 400).toolbar {
            ToolbarItem { Menu { Button("A") {} } label: { Label { Text("String a Wheel") } icon: { picture } }.accessibilityIdentifier("words") }
            ToolbarItem { Menu { Button("A") {} } label: { picture }.accessibilityLabel(Text("Cut the Cloth")).accessibilityIdentifier("labelled") }
            ToolbarItem { Menu { Button("A") {} } label: { Image(systemName: "plus") }.accessibilityIdentifier("symbol") }
            ToolbarItem { Menu { Button("A") {} } label: { picture }.accessibilityIdentifier("wordless") }
        }))
        let menus = canvas.found().filter { $0.role == "menu" }
        XCTAssertEqual(menus.map(\.id), ["words", "labelled", "symbol", "wordless"])
        XCTAssertEqual(menus.map(\.label), ["String a Wheel", "Cut the Cloth", "Add", nil])
    }

    /// A field says it holds several lines when it does, empty or filled:
    /// one of a vertical axis and a `TextEditor`, taller than 44 pt by their
    /// lines; never a one-line field, framed 44 pt tall or not.
    func testAMacFieldOfSeveralLinesSaysSoAndAOneLineFieldFramedTallDoesNot() throws {
        /// AppKit's own field, which a frame around it stretches, as it does
        /// no `TextField` of SwiftUI's.
        struct Framed: NSViewRepresentable {
            func makeNSView(context: Context) -> NSTextField { NSTextField(string: "Seeds") }
            func updateNSView(_ field: NSTextField, context: Context) {}
            func sizeThatFits(_ proposal: ProposedViewSize, nsView: NSTextField, context: Context) -> CGSize? {
                proposal.replacingUnspecifiedDimensions()
            }
        }
        Accessibility.enable()
        let canvas = Canvas(Variant("mac", platform: "Mac", width: 600, height: 700), whole: false)
        defer { canvas.close() }
        canvas.place(NSHostingView(rootView: VStack {
            ForEach(["", "Sow in March"], id: \.self) { text in
                TextField("Notes", text: .constant(text), axis: .vertical).lineLimit(3...)
                TextField("Notes", text: .constant(text), axis: .vertical).textFieldStyle(.plain).lineLimit(3...)
                TextEditor(text: .constant(text)).frame(height: 80)
            }
            TextField("Name", text: .constant("Seeds")).frame(height: 44)
            TextField("Name", text: .constant("Seeds"), axis: .vertical).lineLimit(1)
            Framed().frame(height: 44)
        }))
        for _ in 0..<5 { canvas.turn() }
        let fields = canvas.found().filter { $0.role == "text_field" }
        XCTAssertEqual(fields.map(\.multiline), Array(repeating: true, count: 6) + [false, false, false], "\(fields)")
        XCTAssertEqual(fields.prefix(6).filter { $0.frame.height < 44 }.map(\.frame), [], "as tall as their lines")
        XCTAssertEqual(fields.last?.frame.height, 44, "a one-line field framed that tall")
        let elements = Evidence.elements(fields, png: try canvas.png().png, scale: 2, window: CGSize(width: 600, height: 700))
        XCTAssertEqual(elements.map(\.multiline), fields.map(\.multiline), "the evidence says it")
    }

    /// A selectable `Text`, which AppKit draws in a view of its own, says the
    /// size and the weight the same text not selectable does, whatever fonts
    /// it is set in, and is judged broken or cut as it is; so do a
    /// `LabeledContent`'s label and value. One of 13 pt too faint for its
    /// size, between 3:1 and 4.5:1, says its color too, which `contrast` judges by it.
    func testAMacSelectableTextSaysTheSizeAndWeightOfTheSameTextNotSelectable() throws {
        struct Texts: View {
            var body: some View {
                Text(verbatim: "Cool mornings and steady breeze. Sail to the far atolls.").foregroundStyle(Color(.sRGB, red: 0.55, green: 0.55, blue: 0.55))
                Text(verbatim: "Atolls").font(.title.bold())
                Text(verbatim: "Atolls").font(.system(size: 15, weight: .semibold, design: .rounded))
                Text(verbatim: "Atolls").font(.custom("Georgia", fixedSize: 19))
                Text("\(Text(verbatim: "Far").font(.title.bold())) \(Text(verbatim: "atolls and steady breeze"))")
                Text(verbatim: "Archipelago").frame(width: 40)
                LabeledContent { Text(verbatim: "Steady").font(.title2) } label: { Text(verbatim: "Breeze") }
            }
        }
        Accessibility.enable()
        func texts(_ view: some View) throws -> [Element] {
            let canvas = Canvas(Variant("mac", platform: "Mac", width: 300, height: 500), whole: false)
            defer { canvas.close() }
            canvas.place(NSHostingView(rootView: VStack(spacing: 12) { view }.frame(width: 300, height: 500).background(.white)))
            for _ in 0..<5 { canvas.turn() }
            return Evidence.elements(canvas.found(), png: try canvas.png(opaque: true).png, scale: 2, window: CGSize(width: 300, height: 500), drawings: canvas.drawings)
                .filter { $0.role == "text" && $0.text != "" }
        }
        let plain = try texts(Texts().textSelection(.disabled)), selectable = try texts(Texts().textSelection(.enabled))
        XCTAssertEqual(plain.map(\.points), [13, 22, 15, 19, 13, 13, 13, 17])
        XCTAssertEqual(plain.map(\.weight), ["regular", "bold", "semibold", "regular", "regular", "regular", "regular", "regular"])
        XCTAssertEqual(selectable.map(\.text), plain.map(\.text))
        XCTAssertEqual(selectable.map(\.points), plain.map(\.points))
        XCTAssertEqual(selectable.map(\.weight), plain.map(\.weight))
        XCTAssertEqual(selectable.map(\.misfits), plain.map(\.misfits))
        XCTAssertEqual(selectable.map(\.broken), plain.map(\.broken))
        let faint = try XCTUnwrap(selectable.first)
        XCTAssertEqual([faint.background, faint.foreground], ["#FFFFFF", "#8C8C8C"], "\(faint)")
    }

    /// A `ProgressView` and a `Gauge` are each a `progress`: the message its
    /// text, in the font and the color it is drawn in, never its spinner's
    /// or its bar's, and how far it is its value, none for a spinner's.
    func testAMacProgressViewAndAGaugeAreReadWithTheirMessageAndHowFarTheyAre() throws {
        Accessibility.enable()
        let canvas = Canvas(Variant("mac", platform: "Mac", width: 600, height: 500), whole: false)
        defer { canvas.close() }
        let grey = Color(.sRGB, red: 0.6, green: 0.6, blue: 0.6)
        canvas.place(NSHostingView(rootView: VStack(spacing: 20) {
            ProgressView { Text("Loading your items…").foregroundStyle(grey) }.accessibilityIdentifier("spinner")
            ProgressView(value: 1, total: 4) { Text("Copying").foregroundStyle(grey) }.accessibilityIdentifier("bar")
            ProgressView().accessibilityIdentifier("bare")
            Gauge(value: 15, in: 10...20) { Text("Water") }.accessibilityIdentifier("gauge")
        }.background(.white)))
        for _ in 0..<5 { canvas.turn() }
        let elements = Evidence.elements(canvas.found(), png: try canvas.png(opaque: true).png, scale: 2, window: CGSize(width: 600, height: 500))
            .filter { $0.role == "progress" }
        XCTAssertEqual(elements.map(\.id), ["spinner", "bar", "bare", "gauge"])
        XCTAssertEqual(elements.map(\.text), ["Loading your items…", "Copying", nil, "Water"])
        XCTAssertEqual(elements.map(\.label), elements.map(\.text))
        XCTAssertEqual(elements.map(\.value), [nil, "25%", nil, "50%"])
        XCTAssertTrue(elements.allSatisfy { $0.enabled && $0.frame[2] > 0 && $0.frame[3] > 0 }, "\(elements)")
        for said in elements.prefix(2) {
            XCTAssertEqual(said.points, 13, said.id)
            XCTAssertEqual(said.background, "#FFFFFF", said.id)
            let drawn = try XCTUnwrap(said.foreground.flatMap { UInt32($0.dropFirst(), radix: 16) }, said.id)
            XCTAssertEqual(Double(drawn & 0xFF), 0.6 * 255, accuracy: 8, "\(said.id)'s text, not what turns beside it: \(said)")
        }
        XCTAssertNil(elements.last?.foreground, "a gauge's own drawing is told from its text by nothing")
    }

    /// A Swift Charts `Chart` is a `chart`, one element whatever it draws,
    /// with the label and the value the app gives it, its marks none of
    /// their own: one the app makes one element of
    /// (`.accessibilityElement(children: .ignore)`) as one it leaves as
    /// Swift Charts makes it. A `Gauge` stays a `progress`.
    func testAMacChartIsAChartWithItsLabelAndValueAndItsMarksAreNoneOfTheirOwn() throws {
        Accessibility.enable()
        let canvas = Canvas(Variant("mac", platform: "Mac", width: 600, height: 500), whole: false)
        defer { canvas.close() }
        let laps: [(lap: Int, time: Double)] = [(1, 36.8), (2, 37.2), (3, 38.4)]
        canvas.place(NSHostingView(rootView: VStack {
            Chart {
                ForEach(laps, id: \.lap) { BarMark(x: .value("Lap", "\($0.lap)"), y: .value("Time", $0.time)) }
                RuleMark(y: .value("Target", 38.0)).annotation(position: .top) { Text("Target 38.0") }
            }
            .frame(height: 200)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Laps")
            .accessibilityValue("3 laps, best 36.8")
            .accessibilityIdentifier("laps")
            Chart(laps, id: \.lap) { BarMark(x: .value("Lap", "\($0.lap)"), y: .value("Time", $0.time)) }
                .frame(height: 100)
                .accessibilityLabel("Times")
            Gauge(value: 15, in: 10...20) { Text("Water") }
        }.background(.white)))
        for _ in 0..<5 { canvas.turn() }
        let elements = Evidence.elements(canvas.found(), png: try canvas.png(opaque: true).png, scale: 2, window: CGSize(width: 600, height: 500))
        let charts = elements.filter { $0.role == "chart" }
        XCTAssertEqual(charts.map(\.id), ["laps", "chart"], "\(elements)")
        XCTAssertEqual(charts.map(\.label), ["Laps", "Times"])
        XCTAssertEqual(charts.first?.value, "3 laps, best 36.8")
        XCTAssertEqual(charts.first.map { [$0.frame[2], $0.frame[3]] }, [600, 200], "the chart's own frame")
        XCTAssertEqual(elements.filter { $0.role == "progress" }.map(\.text), ["Water"], "a chart is no progress")
        XCTAssertEqual(elements.filter { ["1", "2", "3", "Target 38.0"].contains($0.label ?? $0.text ?? "") }.map(\.id), [], "a chart's marks are its own")
    }

    /// A chart the app makes one element of with its key, in a selectable
    /// List's section, as the starter's screens hold one, named by its
    /// semantic ID, is a `chart` with its label, its value and its frame,
    /// its marks intervals, of which Swift Charts makes no chart descriptor
    /// (a QA trial of 0.1.86 saw none on the Mac).
    func testAMacChartInAListSectionIsAChart() throws {
        Accessibility.enable()
        let canvas = Canvas(Variant("mac", platform: "Mac", width: 600, height: 500), whole: false)
        defer { canvas.close() }
        canvas.place(NSHostingView(rootView: List(selection: .constant(nil as String?)) {
            Section {
                VStack {
                    Chart {
                        ForEach(0..<3, id: \.self) {
                            RectangleMark(
                                xStart: .value("Feed", Double($0) + 0.7), xEnd: .value("Feed", Double($0) + 1.3),
                                yStart: .value("Rise", 0), yEnd: .value("Rise", Double($0) * 60)
                            )
                        }
                        RuleMark(y: .value("Doubled", 100))
                    }
                    .chartXAxis(.hidden)
                    .chartYAxis { AxisMarks(values: [0, 100, 200]) { _ in AxisGridLine() } }
                    .frame(height: 200)
                    Text("Oldest feed on the left.").font(.caption)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Rise of each feed")
                .accessibilityValue("3 feeds, 1 doubled")
                .semantic("feeds.chart")
            }
            Section { Text("Rye").tag("rye") } header: { Text("Feeds") }
        }))
        for _ in 0..<5 { canvas.turn() }
        let elements = Evidence.elements(canvas.found(), png: try canvas.png(opaque: true).png, scale: 2, window: CGSize(width: 600, height: 500))
        let charts = elements.filter { $0.role == "chart" }
        XCTAssertEqual(charts.map(\.id), ["feeds.chart"], "\(elements)")
        XCTAssertEqual(charts.map(\.label), ["Rise of each feed"])
        XCTAssertEqual(charts.map(\.value), ["3 feeds, 1 doubled"])
        XCTAssertGreaterThanOrEqual(charts.first?.frame[3] ?? 0, 200, "the chart's own frame")
        XCTAssertEqual(elements.filter { $0.role == "progress" }.map(\.id), [], "a chart is no progress")
    }

    /// Only a chart's marks make one: an element the app makes one of over
    /// plain views with nothing under them, which Swift Charts orders for
    /// VoiceOver as it does no view of its own, is none; nor is a container
    /// for a chart a group of its own holds, which is the chart (macOS 27.2).
    func testAMacElementOfPlainViewsIsNoChartNorAContainerOfAGroupWithOne() throws {
        Accessibility.enable()
        let canvas = Canvas(Variant("mac", platform: "Mac", width: 600, height: 500), whole: false)
        defer { canvas.close() }
        canvas.place(NSHostingView(rootView: VStack {
            HStack { Text("12"); Text("30"); Text("7") }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Totals")
            VStack {
                Button("Add") {}.accessibilityIdentifier("add")
                VStack {
                    Text("Rise of each feed")
                    Chart { ForEach(0..<3, id: \.self) { BarMark(x: .value("Feed", "\($0)"), y: .value("Rise", $0 * 40)) } }
                        .frame(height: 100)
                }
                .accessibilityElement(children: .contain)
                .accessibilityIdentifier("rise")
            }
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("feeds")
        }.background(.white)))
        for _ in 0..<5 { canvas.turn() }
        let elements = Evidence.elements(canvas.found(), png: try canvas.png(opaque: true).png, scale: 2, window: CGSize(width: 600, height: 500))
        XCTAssertEqual(elements.filter { $0.role == "chart" }.map(\.id), ["rise"], "\(elements.map { "\($0.id ?? "-"):\($0.role)" })")
        XCTAssertEqual(elements.filter { $0.id == "feeds" }.map(\.role), ["container"])
    }

    /// How far a `progress` is, is counted from its least: a view an app
    /// describes itself gives its own bounds, where SwiftUI's and AppKit's
    /// bars are told as 0 to 1 (macOS 27.2). A slider, whose bounds are
    /// numbers too, is given no such value, and a Stepper, which has a value
    /// and a role no element is read from, is no progress.
    func testAMacProgressIsCountedFromItsLeastAndNoOtherControlIsOne() {
        struct Bar: NSViewRepresentable {
            func makeNSView(context: Context) -> NSView {
                let bar = NSView()
                bar.setAccessibilityElement(true)
                bar.setAccessibilityRole(.progressIndicator)
                bar.setAccessibilityMinValue(10)
                bar.setAccessibilityMaxValue(20)
                bar.setAccessibilityValue(15)
                return bar
            }
            func updateNSView(_ bar: NSView, context: Context) {}
        }
        Accessibility.enable()
        let canvas = Canvas(Variant("mac", platform: "Mac", width: 300, height: 200), whole: false)
        defer { canvas.close() }
        canvas.place(NSHostingView(rootView: VStack {
            Bar().frame(height: 20)
            Slider(value: .constant(15), in: 10...20) { Text("Heat") }
            Stepper("Servings", value: .constant(4), in: 1...12)
        }))
        for _ in 0..<5 { canvas.turn() }
        let found = canvas.found().filter { ["progress", "slider"].contains($0.role) }
        XCTAssertEqual(found.map(\.role), ["progress", "slider"], "\(found)")
        XCTAssertEqual(found.map(\.value), ["50%", nil])
    }

    /// A `Table`'s cells and its header are the system's, each a `part`,
    /// with the fill its row is drawn in: alternating, selected. What the app
    /// draws in a cell is none of the system's, its text read in its color;
    /// nor is a group or a view of AppKit's it draws in a List's row, or the
    /// card beside the Table.
    func testAMacTablesCellsAreTheSystemsAndWhatTheAppDrawsInThemIsNot() throws {
        struct Leg: Identifiable { let id: String }
        struct Boxed: NSViewRepresentable {
            func makeNSView(context: Context) -> NSView {
                let view = NSView()
                view.setAccessibilityElement(true)
                view.setAccessibilityRole(.group)
                return view
            }
            func updateNSView(_ view: NSView, context: Context) {}
        }
        Accessibility.enable()
        let legs = ["Biella", "Fanes", "Lagazuoi", "Nuvolau"].map(Leg.init)
        let canvas = Canvas(Variant("mac", platform: "Mac", width: 700, height: 600), whole: false)
        defer { canvas.close() }
        canvas.place(NSHostingView(rootView: VStack(spacing: 0) {
            Table(legs, selection: .constant("Biella")) {
                TableColumn("Night at") { Text($0.id) }
                TableColumn("Climb") { _ in HStack { Text("0 m"); GroupBox { Text("Rest") } } }
            }
            .frame(height: 250)
            List(legs) { leg in HStack { GroupBox { Text("Hut") }; Boxed().frame(width: 40, height: 20) } }.frame(height: 200)
            GroupBox { Text("Card") }
        }.background(.white)))
        for _ in 0..<5 { canvas.turn() }
        let elements = Evidence.elements(canvas.found(), png: try canvas.png(opaque: true).png, scale: 2, window: CGSize(width: 700, height: 600))
        let parts = elements.filter { $0.role == "container" && $0.part }
        XCTAssertEqual(parts.count, 9, "two cells a row and the header: \(parts)")
        for leg in legs {
            let name = try XCTUnwrap(elements.first { $0.text == leg.id })
            func holds(_ cell: Element) -> Bool { cell.frame[1] <= name.frame[1] && cell.frame[1] + cell.frame[3] >= name.frame[1] + name.frame[3] }
            let row = parts.filter(holds)
            XCTAssertEqual(row.count, 2, "\(leg.id)'s row: \(row)")
            XCTAssertEqual(Set(row.map(\.background)).count, 1, "one fill along the row: \(row)")
            XCTAssertEqual(name.background, row.first?.background, "the text is drawn on its row's fill")
            XCTAssertNotNil(name.foreground, "its color is read, the cell no part its words leave out")
        }
        XCTAssertEqual(Set(parts.map(\.background)).count, 3, "the selected row's fill, and the two that alternate: \(parts)")
        let own = elements.filter { $0.role == "container" && !$0.part && $0.frame[2] < 400 }
        XCTAssertGreaterThanOrEqual(own.count, 4 + 4 + 4 + 1, "the app's groups in the cells, in the List's rows and beside them: \(own)")
    }

    /// A Slider is as tall as its control size, whatever its frame: the
    /// height review leaves unjudged on a Mac (`regular_height`).
    func testAMacSliderIsAsTallAsItsControlSizeWhateverItsFrame() {
        Accessibility.enable()
        let canvas = Canvas(Variant("mac", platform: "Mac", width: 300, height: 200), whole: false)
        defer { canvas.close() }
        canvas.place(NSHostingView(rootView: VStack {
            Slider(value: .constant(0.5))
            Slider(value: .constant(0.5)).frame(height: 44)
            Slider(value: .constant(0.5)).controlSize(.small)
        }))
        for _ in 0..<5 { canvas.turn() }
        XCTAssertEqual(canvas.found().filter { $0.role == "slider" }.map(\.frame.height), [16, 16, 14])
    }

    /// A drawing that is a slider to VoiceOver is a `slider` as tall as it
    /// is drawn, which tells it from a stock one.
    func testAMacDrawingRepresentedByASliderIsAsTallAsItIsDrawn() {
        Accessibility.enable()
        let canvas = Canvas(Variant("mac", platform: "Mac", width: 300, height: 300), whole: false)
        defer { canvas.close() }
        canvas.place(NSHostingView(rootView: SwiftUI.Canvas { context, size in
            context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(.blue))
        }
        .frame(width: 100, height: 200)
        .accessibilityRepresentation { Slider(value: .constant(0.5)) { Text(verbatim: "Float") } }))
        for _ in 0..<5 { canvas.turn() }
        XCTAssertEqual(canvas.found().filter { $0.role == "slider" }.map(\.frame.height), [200])
    }

    /// A `Picker`'s radio button is a `radio`, as tall as its control size
    /// and no less than the height review leaves unjudged on a Mac at
    /// `.regular` (`regular_height`), in a grouped Form or not, and as far
    /// from the next as review leaves unjudged (`radio_gap_down`,
    /// `radio_gap_along`); a segment and a `TabView`'s tab, radio buttons to
    /// AppKit too, are each a `tab`.
    func testAMacRadioButtonIsNoTabAndAsTallAsItsControlSize() {
        Accessibility.enable()
        func read(_ view: some View) -> [Found] {
            let canvas = Canvas(Variant("mac", platform: "Mac", width: 500, height: 400), whole: false)
            defer { canvas.close() }
            canvas.place(NSHostingView(rootView: view))
            for _ in 0..<5 { canvas.turn() }
            return canvas.found().filter { ["radio", "tab"].contains($0.role) }
        }
        let picker = Picker("Worn", selection: .constant(1)) { ForEach(0..<4, id: \.self) { Text("A choice of words, number \($0)").tag($0) } }
        for (stock, mini) in [
            (read(Form { picker.pickerStyle(.inline) }.formStyle(.grouped)), read(Form { picker.pickerStyle(.inline) }.formStyle(.grouped).controlSize(.mini))),
            (read(picker.pickerStyle(.radioGroup)), read(picker.pickerStyle(.radioGroup).controlSize(.mini))),
        ] {
            XCTAssertEqual((stock + mini).map(\.role), Array(repeating: "radio", count: 8))
            XCTAssertEqual(stock.map(\.selected), [false, true, false, false])
            XCTAssertTrue(stock.allSatisfy { (16..<20).contains($0.frame.height) }, "\(stock.map(\.frame))")
            XCTAssertEqual(mini.map(\.frame.height), [12, 12, 12, 12])
            for group in [stock, mini] {
                for (one, next) in zip(group, group.dropFirst()) {
                    XCTAssertEqual(next.frame.minY - one.frame.maxY, 6, accuracy: 0.5)
                }
            }
        }
        let along = read(Picker("Worn", selection: .constant(1)) { ForEach(0..<3, id: \.self) { Text("No. \($0)").tag($0) } }.pickerStyle(.radioGroup).horizontalRadioGroupLayout())
        XCTAssertEqual(along.count, 3)
        for (one, next) in zip(along, along.dropFirst()) {
            XCTAssertEqual(next.frame.minX - one.frame.maxX, 8, accuracy: 0.5)
        }
        XCTAssertEqual(read(picker.pickerStyle(.segmented)).map(\.role), ["tab", "tab", "tab", "tab"])
        XCTAssertEqual(read(TabView {
            Text("Worn today").tabItem { Text("Today") }
            Text("Worn before").tabItem { Text("Before") }
        }).map(\.role), ["tab", "tab"])
    }

    /// A tinted Slider in a grouped Form is drawn as the Mac layers it,
    /// in a pane, an inspector and a sidebar: its groove, vibrant over
    /// glass, under its fill, and its knob white over both. The fill is the
    /// tint to within 6: macOS lays a groove, 20 levels from what is under
    /// it, between the tint and a second coat of it at three quarters, and
    /// each layer rounds.
    func testAMacSlidersFillIsItsTintAndItsKnobWhiteOverItsGrooveWhereverItsFormStands() throws {
        Accessibility.enable()
        let tint = [0x8E, 0x2F, 0x3E]
        let form = Form {
            Section {
                Slider(value: .constant(4), in: 0...8, step: 1) { Text(verbatim: "Stepped") }.accessibilityIdentifier("stepped")
                Slider(value: .constant(4), in: 0...8) { Text(verbatim: "Smooth") }.accessibilityIdentifier("smooth")
            }
        }.formStyle(.grouped).labelsHidden().tint(Color(.sRGB, red: 0x8E / 255, green: 0x2F / 255, blue: 0x3E / 255))
        let places: [(String, AnyView)] = [
            ("pane", AnyView(form)),
            ("inspector", AnyView(Color.clear.inspector(isPresented: .constant(true)) { form.inspectorColumnWidth(340) })),
            ("sidebar", AnyView(NavigationSplitView { form.navigationSplitViewColumnWidth(340) } detail: { Color.clear })),
        ]
        for dark in [false, true] {
            for (place, view) in places {
                let canvas = Canvas(Variant("mac", platform: "Mac", width: 1000, height: 700, dark: dark), whole: false)
                defer { canvas.close() }
                canvas.place(NSHostingView(rootView: view))
                for _ in 0..<5 { canvas.turn() }
                let found = canvas.found()
                let path = out.appendingPathComponent("slider-\(place)-\(dark).png")
                try Session.write(try canvas.png(opaque: true).png, to: path)
                let pixels = try Pixels(path.path)
                for id in ["stepped", "smooth"] {
                    let at = "\(id), \(place), dark \(dark)"
                    let frame = try XCTUnwrap(found.first { $0.id == id }, "\(at): \(found)").frame
                    func color(_ x: Double) -> [Int] {
                        let pixel = pixels.within(x: x, y: frame.midY, width: 0.5, height: 0.5)[0]
                        return [pixel.red, pixel.green, pixel.blue].map { Int(($0 * 255).rounded()) }
                    }
                    let fill = color(frame.minX + frame.width * 0.3), knob = color(frame.midX)
                    XCTAssertTrue(zip(fill, tint).allSatisfy { abs($0 - $1) <= 6 }, "\(at): the fill is \(fill), the tint \(tint)")
                    XCTAssertTrue(knob.allSatisfy { $0 >= 250 }, "\(at): the knob is \(knob)")
                }
            }
        }
    }

    /// A grouped Form's stock rows are read as the Mac shows them: each row
    /// a `container` of its section's fill, the section keeping its own; a
    /// `LabeledContent`'s value once, named by its own text, though two
    /// alike are two; a `DatePicker` one control with its ID, label, value
    /// and state, its arrows and calendar none of their own. A stack an app
    /// spaces stays in one row, and a row with no separator is a row too.
    func testAMacFormsRowsAreContainersItsValuesSaidOnceAndADatePickerOneControl() throws {
        Accessibility.enable()
        let canvas = Canvas(Variant("mac", platform: "Mac", width: 700, height: 700), whole: false)
        defer { canvas.close() }
        let day = Date(timeIntervalSince1970: 1_700_000_000)
        canvas.place(NSHostingView(rootView: Form {
            Section {
                LabeledContent { Text("Fritz Coffee").accessibilityIdentifier("roaster") } label: { Text("Roaster") }
                LabeledContent { HStack { Text("Twice"); Text("Twice") } } label: { Text("Said") }
                DatePicker(selection: .constant(day), displayedComponents: .date) { Text("Roasted On") }.accessibilityIdentifier("roasted")
                DatePicker(selection: .constant(day), displayedComponents: .date) { Text("Opened") }
                    .datePickerStyle(.graphical).disabled(true).accessibilityIdentifier("opened")
                VStack(alignment: .leading, spacing: 18) { Text("First"); Text("Second") }.listRowSeparator(.hidden)
                Text("Last")
            }
            Section { Text("Alone") }
        }.formStyle(.grouped).environment(\.locale, Locale(identifier: "en_US")).environment(\.timeZone, .gmt)))
        for _ in 0..<5 { canvas.turn() }
        let found = canvas.found()
        func texts(_ text: String) -> [Found] { found.filter { $0.text == text } }
        XCTAssertEqual(texts("Fritz Coffee").map(\.label), ["Fritz Coffee"], "\(found)")
        XCTAssertEqual(texts("Fritz Coffee").map(\.id), ["roaster"])
        XCTAssertEqual(texts("Twice").map(\.label), ["Twice", "Twice"])
        let dates = found.filter { $0.role == "picker" }
        XCTAssertEqual(dates.map(\.id), ["roasted", "opened"])
        XCTAssertEqual(dates.map(\.label), ["Roasted On", "Opened"])
        XCTAssertEqual(dates.map(\.value), ["Nov 14, 2023", "Nov 14, 2023"])
        XCTAssertEqual(dates.map(\.enabled), [true, false])
        XCTAssertEqual(found.filter { $0.role == "button" && !($0.label == "scroll bar") }.map(\.frame), [], "no part of a date picker")

        let elements = Evidence.elements(found, png: try canvas.png().png, scale: 2, window: CGSize(width: 700, height: 700))
        /// The smallest container holding the element showing `text`.
        func row(_ text: String) throws -> Element {
            let held = try XCTUnwrap(elements.first { $0.text == text }).frame
            func rect(_ f: [Double]) -> CGRect { CGRect(x: f[0], y: f[1], width: f[2], height: f[3]) }
            return try XCTUnwrap(elements.filter { $0.role == "container" && rect($0.frame).contains(rect(held)) }
                .min { $0.frame[2] * $0.frame[3] < $1.frame[2] * $1.frame[3] })
        }
        let rows = try ["Roaster", "Said", "Roasted On", "Opened", "First", "Last", "Alone"].map(row)
        XCTAssertEqual(Set(rows.map(\.id)).count, 7, "a row each: \(rows)")
        XCTAssertEqual(try row("Second"), try row("First"), "one row's stack")
        let last = try row("Last"), first = try row("Roaster")
        let section = try XCTUnwrap(elements.first {
            $0.role == "container" && $0.frame[1] == first.frame[1] && $0.frame[3] == last.frame[1] + last.frame[3] - first.frame[1]
        }, "the section its rows fill: \(elements)")
        XCTAssertNotNil(section.background)
        XCTAssertEqual(Set(rows.map(\.background)), [section.background], "its rows show its fill")
        XCTAssertEqual(elements.filter { $0.role == "container" && $0.frame == rows[6].frame }.count, 1, "a section of one row is its row")
    }

    /// A grouped Form's sections are filled as macOS fills them where the
    /// Form stands (`mac_form_section`, tokens/system.mbt, holds each): a
    /// pane's and a sheet's alike, an inspector's, over its glass, a level
    /// lighter in light. A section is read by it, not by the picture most
    /// of it shows. The fill lies under its rows: that picture keeps its
    /// color, and a separator is drawn over a row's own.
    func testAMacFormsSectionIsFilledUnderItsRowsInAPaneAnInspectorAndASheet() throws {
        Accessibility.enable()
        let token = Color(.sRGB, red: 0x4A / 255, green: 0x44 / 255, blue: 0x40 / 255)
        let form = Form {
            Section {
                token.frame(height: 100).accessibilityElement().accessibilityLabel(Text(verbatim: "Picture"))
                    .accessibilityAddTraits(.isImage).accessibilityIdentifier("picture")
            }
            Section { TextField("Name", text: .constant("Read")).accessibilityIdentifier("field") }
            Section {
                Text(verbatim: "First").accessibilityIdentifier("first")
                Text(verbatim: "Second")
            }.listRowBackground(token)
        }.formStyle(.grouped)
        let places: [(String, AnyView, String)] = [
            ("pane", AnyView(form), "#F7F7F7"),
            ("inspector", AnyView(Color.clear.inspector(isPresented: .constant(true)) { form.inspectorColumnWidth(340) }), "#F8F8F8"),
            ("sheet", AnyView(Color.clear.sheet(isPresented: .constant(true)) { form.frame(width: 440, height: 400) }), "#F7F7F7"),
        ]
        for dark in [false, true] {
            for (place, view, light) in places {
                let canvas = Canvas(Variant("mac", platform: "Mac", width: 1000, height: 700, dark: dark), whole: false)
                defer { canvas.close() }
                canvas.place(NSHostingView(rootView: view))
                for _ in 0..<5 { canvas.turn() }
                let at = "\(place), dark \(dark)"
                let png = try canvas.png(opaque: true).png
                let elements = Evidence.elements(canvas.found(), png: png, scale: 2, window: canvas.size)
                func rect(_ id: String) throws -> CGRect {
                    let f = try XCTUnwrap(elements.first { $0.id == id }, "\(at): no \(id) in \(elements)").frame
                    return CGRect(x: f[0], y: f[1], width: f[2], height: f[3])
                }
                for id in ["picture", "field"] {
                    let held = try rect(id)
                    let section = elements.filter {
                        $0.role == "container" && CGRect(x: $0.frame[0], y: $0.frame[1], width: $0.frame[2], height: $0.frame[3]).contains(held)
                    }.min { $0.frame[2] * $0.frame[3] < $1.frame[2] * $1.frame[3] }
                    XCTAssertEqual(section?.background, dark ? "#252525" : light, "\(at): the section of \(id)")
                }
                let pixels = try XCTUnwrap(TideHost.Pixels(png, scale: 2))
                XCTAssertEqual(pixels.dominant(in: try rect("picture"), excluding: []), "#4A4440", "\(at): the picture")
                // Right of the row's text, down past its lower edge.
                let first = try rect("first")
                let edge = CGRect(x: first.maxX + 20, y: first.maxY + 8, width: 10, height: 5)
                let line = (0..<10).compactMap { pixels.dominant(in: CGRect(x: edge.minX, y: edge.minY + CGFloat($0) / 2, width: edge.width, height: 0.5), excluding: []) }
                XCTAssertGreaterThan(Set(line).count, 1, "\(at): no separator over the row's own color: \(line)")
            }
        }
    }

    /// macOS draws a grouped Form's header at its rows' size in a pane, and
    /// smaller and closer to its section in an inspector (`form_header`,
    /// `form_inspector_gap`, review/rules.mbt): the first section's and the
    /// next one's alike.
    func testAMacFormsHeaderIsSmallerAndCloserToItsSectionInAnInspector() throws {
        Accessibility.enable()
        let form = Form {
            ForEach(["A", "B"], id: \.self) { name in
                Section { Text(verbatim: "Row \(name)") } header: { Text(verbatim: "Head \(name)") }
            }
        }.formStyle(.grouped)
        let places: [(String, AnyView, points: Double, gap: Double)] = [
            ("pane", AnyView(form), 13, 10),
            ("inspector", AnyView(Color.clear.inspector(isPresented: .constant(true)) { form.inspectorColumnWidth(340) }), 11, 6),
        ]
        for (place, view, points, gap) in places {
            let canvas = Canvas(Variant("mac", platform: "Mac", width: 1000, height: 700), whole: false)
            defer { canvas.close() }
            canvas.place(NSHostingView(rootView: view))
            for _ in 0..<5 { canvas.turn() }
            let elements = Evidence.elements(canvas.found(), png: try canvas.png(opaque: true).png, scale: 2, window: canvas.size)
            for name in ["A", "B"] {
                let header = try XCTUnwrap(elements.first { $0.text == "Head \(name)" }, "\(place): \(elements)")
                let row = try XCTUnwrap(elements.first { $0.text == "Row \(name)" }, "\(place): \(elements)")
                let foot = header.frame[1] + header.frame[3]
                let section = try XCTUnwrap(elements.filter { $0.role == "container" && $0.frame[1] >= foot }.min { $0.frame[1] < $1.frame[1] })
                XCTAssertTrue(header.heading, place)
                XCTAssertEqual(header.points, points, place)
                XCTAssertEqual(row.points, 13, place)
                XCTAssertEqual(section.frame[1] - foot, gap, place)
            }
        }
    }

    /// A Stepper's arrows are read enabled exactly when they are: the
    /// increment below its upper bound, the decrement above its lower one,
    /// at the middle, the minimum and the maximum of its range.
    func testAMacSteppersArrowsAreEnabledWithinItsRange() throws {
        for (value, increment, decrement) in [(4, true, true), (1, true, false), (7, false, true)] {
            let canvas = Canvas(Variant("mac", platform: "Mac", width: 500, height: 300), whole: false)
            defer { canvas.close() }
            canvas.place(NSHostingView(rootView: Form { Stepper("Days: \(value)", value: .constant(value), in: 1...7) }))
            let arrows = canvas.found().filter { $0.part && $0.label == "Days: \(value)" }.sorted { $0.frame.minY < $1.frame.minY }
            XCTAssertEqual(arrows.count, 2, "the arrows at \(value) of 1…7: \(arrows)")
            XCTAssertEqual(arrows.map(\.enabled), [increment, decrement], "increment, decrement at \(value) of 1…7: \(arrows)")
        }
    }

    /// A capture's undrawn presentations fail its scenario in the manifest,
    /// beside the scenario's own failed expectations.
    func testACaptureMissingWhatItsScenarioPresentsFailsTheScenario() {
        var drawn = Samples.capture
        drawn.undrawn = nil
        drawn.presentation.scroll = "add"
        XCTAssertNil(Captures.failing(host.catalog, [drawn])["list-two"])
        var alert = drawn
        alert.undrawn = ["an alert"]
        let failing = Captures.failing(host.catalog, [drawn, alert])
        XCTAssertEqual(failing["list-two"], ["list-two presents an alert this host does not draw: its capture shows the screen without it (`tide-xcode help captures`)"])
    }

    /// A capture whose elements leave out what its scenario expects shown
    /// fails the scenario, naming the ID and the variants it is left out
    /// in; one whose screen holds more than its frame fails alike, unless
    /// the ID is laid out past the frame (`past`), and one recorded before
    /// captures carried that is not judged.
    func testACaptureLeavingOutWhatItsScenarioExpectsShownFailsTheScenario() {
        var drawn = Samples.capture
        drawn.scenario = "detail"
        drawn.undrawn = nil
        drawn.beyond = nil
        drawn.presentation.scroll = nil
        drawn.roleless = []
        var toggle = Samples.capture.elements[0]
        toggle.id = "detail.toggle"
        drawn.elements = [toggle]
        XCTAssertNil(Captures.failing(host.catalog, [drawn])["detail"])
        var bare = drawn, other = drawn
        bare.elements = []
        other.elements = []
        other.variant = "ipad-light"
        XCTAssertEqual(Captures.failing(host.catalog, [drawn, bare, other, bare])["detail"],
                       ["detail expects detail.toggle shown, which its capture in \(bare.variant), ipad-light does not show: \(Captures.unshownMend)"])
        var long = bare
        long.host = HostPlatform.macOS.rawValue
        long.beyond = Beyond([.init(shown: .zero, above: 0, below: 200)])
        long.past = []
        XCTAssertEqual(Captures.failing(host.catalog, [long])["detail"],
                       ["detail expects detail.toggle shown, which its capture in \(bare.variant) does not show: \(Captures.unshownMend)"])
        long.past = ["detail.toggle"]
        XCTAssertNil(Captures.failing(host.catalog, [long])["detail"], "laid out below the frame")
        long.past = nil
        XCTAssertNil(Captures.failing(host.catalog, [long])["detail"], "recorded before captures carried past")
        // Variants that leave out other IDs of one scenario are told apart.
        var failure = Samples.capture.elements[0]
        failure.id = "tasks.failure"
        var none = bare, some = other
        none.scenario = "list-failure"
        some.scenario = "list-failure"
        some.elements = [failure]
        XCTAssertEqual(Captures.failing(host.catalog, [none, some])["list-failure"], [
            "list-failure expects tasks.failure, tasks.retry shown, which its capture in \(bare.variant) does not show: \(Captures.unshownMend)",
            "list-failure expects tasks.retry shown, which its capture in ipad-light does not show: \(Captures.unshownMend)",
        ])
    }

    /// An ID a scenario expects shown that the host read drawn with a label
    /// and no role, an element it leaves out of `elements`, fails the
    /// scenario naming the missing role and the trait that gives it, in
    /// place of the advice for a screen drawn without it; where the host
    /// cannot tell, both are named, the role first.
    func testAnExpectedIDDrawnWithALabelAndNoRoleFailsNamingTheRole() {
        var drawn = Samples.capture
        drawn.scenario = "detail"
        drawn.undrawn = nil
        drawn.beyond = nil
        drawn.presentation.scroll = nil
        drawn.elements = []
        drawn.roleless = ["detail.toggle"]
        var hidden = drawn, untold = drawn
        hidden.variant = "ipad-light"
        hidden.roleless = []
        untold.variant = "mac-light"
        untold.roleless = nil
        let failing = Captures.failing(host.catalog, [drawn, hidden, untold])["detail"] ?? []
        let role = "`detail.toggle` is drawn but has no role: give it one (`.accessibilityAddTraits(.isImage)` for a drawing, `.isButton`, …, or `.accessibilityRepresentation { Slider(…) }` for a drawn control), as `tide-xcode help captures` says an element with a label and no role is in no evidence"
        XCTAssertEqual(failing, [
            "detail expects detail.toggle shown, which its capture in \(drawn.variant) does not show: \(role)",
            "detail expects detail.toggle shown, which its capture in ipad-light does not show: \(Captures.unshownMend)",
            "detail expects detail.toggle shown, which its capture in mac-light does not show: if it is drawn, \(role); if not, \(Captures.unshownMend)",
        ])
    }

    /// Where an iOS capture's content runs past its frame, an ID it neither
    /// shows nor lays out may be a row iOS has not made: it fails still, told
    /// so with the scenario that scrolls to it, never that the screen was
    /// drawn without it. One drawn with no role is told that; a Mac's, or a
    /// frame that holds it all, as before.
    func testAnIOSCaptureThatScrollsTellsAnIDItLeavesOutMayLieOutOfTheFrame() {
        var long = Samples.capture
        long.scenario = "detail"
        long.undrawn = nil
        long.presentation.scroll = nil
        long.elements = []
        long.roleless = []
        long.host = HostPlatform.iOS.rawValue
        long.beyond = Beyond([.init(shown: .zero, above: 0, below: 388)])
        long.past = ["evening.strays"]
        func told(_ capture: Capture) -> String { Captures.failing(host.catalog, [capture])["detail"]?.joined() ?? "" }
        XCTAssertTrue(told(long).contains("`scroll: \"detail.toggle\"`"), told(long))
        XCTAssertFalse(told(long).contains("drawn without it"), told(long))
        XCTAssertTrue(told(long).contains("so it may lie there"), told(long))
        XCTAssertTrue(Captures.Unshown.unmade.mend(["a", "b"]).contains("so each may lie there"))
        var roleless = long, whole = long, mac = long
        roleless.roleless = ["detail.toggle"]
        XCTAssertTrue(told(roleless).contains("has no role"), told(roleless))
        whole.beyond = nil
        whole.past = nil
        mac.host = HostPlatform.macOS.rawValue
        for capture in [whole, mac] { XCTAssertTrue(told(capture).hasSuffix(Captures.unshownMend), told(capture)) }
    }

    /// On the Mac, a scenario expecting its screen's title (the ID its
    /// semantics gives the role `title`) where no view draws it is told the
    /// Mac draws that title as the window's, whether its screen scrolls or
    /// not; another ID it leaves out, or the title on iOS, is told as before.
    func testAMacCaptureLeavingOutTheScreensTitleNamesTheWindowsTitle() {
        var drawn = Samples.capture
        drawn.scenario = "detail"
        drawn.undrawn = nil
        drawn.presentation.scroll = nil
        drawn.elements = []
        drawn.roleless = nil
        drawn.host = HostPlatform.macOS.rawValue
        drawn.semantics = [SemanticItem("detail.toggle", role: "title", label: "Buy milk")]
        drawn.beyond = nil
        // Kumys's detail at a9e3b84: the en frames scroll, the ba ones fit.
        let variants = ["mac-light-en-large", "mac-light-ba-large", "mac-dark-en-large", "mac-dark-ba-large"]
        let captures = variants.map { variant in
            var capture = drawn
            capture.variant = variant
            if variant.contains("-en-") {
                capture.beyond = Beyond([.init(shown: .zero, above: 0, below: 200)])
                capture.past = []
            }
            return capture
        }
        let window = Captures.Unshown.windowTitle.mend(["detail.toggle"])
        XCTAssertTrue(window.contains("window's title"), window)
        XCTAssertEqual(Captures.failing(host.catalog, captures)["detail"],
                       ["detail expects detail.toggle shown, which its capture in \(variants.joined(separator: ", ")) does not show: \(window)"])
        drawn.variant = "mac-light"
        var phone = drawn
        phone.host = HostPlatform.iOS.rawValue
        phone.roleless = []
        XCTAssertEqual(Captures.failing(host.catalog, [phone])["detail"],
                       ["detail expects detail.toggle shown, which its capture in mac-light does not show: \(Captures.unshownMend)"])
    }

    /// A frame is one screen of its content: its capture says how much lies
    /// above and below it, and nothing when it shows all. A scenario that
    /// names an item is captured scrolled to it, and fails where its screen
    /// does not follow.
    func testACaptureSaysWhatItsScreenHoldsBeyondItAndAScenarioScrollsToTheRest() throws {
        func drawn(_ scenario: String) throws -> Capture {
            try Captures.capture(host, scenario, variant: "mac-light", to: out.appendingPathComponent("\(scenario).png").path)
        }
        let top = try drawn("list-long"), end = try drawn("list-end")
        XCTAssertEqual(top.beyond?.above, 0)
        XCTAssertGreaterThan(try XCTUnwrap(top.beyond).below, 100)
        XCTAssertFalse(top.elements.contains { $0.id == "task-40" })
        XCTAssertEqual(end.beyond, top.beyond.map { Beyond([.init(shown: .zero, above: CGFloat($0.below), below: 0)])! })
        XCTAssertTrue(end.elements.contains { $0.id == "task-40" })
        for whole in ["list-loaded", "list-empty", "detail", "settings", "compose"] { XCTAssertNil(try drawn(whole).beyond, whole) }
        XCTAssertNil(Captures.failing(host.catalog, [end])["list-end"])
        var unmoved = end
        unmoved.elements = top.elements
        unmoved.beyond = top.beyond
        let unshown = try XCTUnwrap(Captures.failing(host.catalog, [unmoved])["list-end"])
        XCTAssertEqual(unshown.count, 1)
        // The Mac's own cause, which an app that names it and follows it has
        // left (a 2026-12-20 QA trial); the iOS host's message has no need of it.
        XCTAssertTrue(unshown[0].contains("on the Mac give the ID to one view, never to an `if`/`else` or `switch`"), unshown[0])
        var onIOS = unmoved
        onIOS.host = "iOS"
        XCTAssertFalse(try XCTUnwrap(Captures.failing(host.catalog, [onIOS])["list-end"]?.first).contains("on the Mac"))
        // A session's switch to the scenario, finished, shows the same part.
        ok(HostCommand(.open, session: "a", scenario: "list-loaded"))
        ok(HostCommand(.scenario, session: "a", scenario: "list-end", finished: true))
        XCTAssertEqual(capture("a", "switched").beyond, end.beyond)
    }

    /// A scroll that moved its content and left its target unshown went to
    /// where the target is laid out, not to where `.position` draws it: its
    /// scenario is told of placing, and not of the `.semantic` and
    /// `.scrolls` it has. One whose content stays at its top is told of those.
    func testAScrollTargetPlacedByPositionIsToldOfPlacing() throws {
        let module = try LoadedModule(
            describe: { Module<Plan>.describe() }, call: { Module<Plan>.call($0) },
            render: { Module<Plan>.render($0, $1) },
            free: { free($0) }, from: "Plan"
        )
        func fault(_ scenario: String, above: (Int) -> Bool) throws -> String {
            let session = try Session(id: scenario, prototype: "Plan", scenario: scenario, variant: Plan.variants[0],
                                      reply: module.ask(ModuleRequest(.start, scenario: scenario)))
            defer { session.close() }
            session.present(Presentation(scroll: "bed-deep"))
            try session.draw(module)
            let capture = try session.capture(as: out.appendingPathComponent("plan.png"), revision: "r1").capture
            XCTAssertTrue(above(try XCTUnwrap(capture.beyond).above), "\(scenario): \(String(describing: capture.beyond))")
            let faults = try XCTUnwrap(Captures.failing(module.catalog, [capture])[scenario], "\(capture.elements.map(\.id))")
            XCTAssertEqual(faults.count, 1)
            return faults[0]
        }
        let placed = try fault("followed") { $0 > 0 }
        XCTAssertTrue(placed.contains("`.position` or `.offset`"), placed)
        XCTAssertFalse(placed.contains("`.semantic(_:)`") || placed.contains("`.scrolls(_:)`"), placed)
        let still = try fault("unfollowed") { $0 == 0 }
        XCTAssertTrue(still.contains("name the control by `.semantic(_:)` and have its `Form` or `List` follow by `.scrolls(_:)`"), still)
        XCTAssertFalse(still.contains("`.position`"), still)
    }

    /// ADR 0002: the macOS host draws macOS alone. A mobile variant is
    /// refused wherever it is asked for, by the session itself, and every
    /// run over the catalog leaves it out and names it, keeping the Mac
    /// results; nothing falls back to drawing it here.
    func testTheMacHostDrawsNoMobileVariantAndNamesWhatItLeavesOut() throws {
        let phone = "variant iphone-light is an iPhone screen, and only an iOS host renders iOS"
        XCTAssertTrue(host.handle(HostCommand(.open, session: "p", scenario: "list-loaded", variant: "iphone-light")).error!.hasPrefix(phone))
        XCTAssertEqual(host.sessionIDs, [])
        XCTAssertEqual(ok(HostCommand(.open, session: "a", scenario: "list-loaded")).session!.variant, "mac-light", "the first variant this host draws")
        XCTAssertTrue(host.handle(HostCommand(.variant, session: "a", variant: "ipad-light")).error!.hasPrefix("variant ipad-light is an iPad screen"))
        XCTAssertEqual(ok(HostCommand(.inspect, session: "a")).session!.variant, "mac-light")
        let wrong = Variant("iphone", platform: "iPhone", width: 1024, height: 720)
        XCTAssertThrowsError(try Captures.capture(host, "detail", store: wrong, to: out.appendingPathComponent("x.png").path)) { error in
            XCTAssertTrue("\(error)".hasPrefix("variant iphone is an iPhone screen"), "\(error)")
        }
        XCTAssertFalse(FileManager.default.fileExists(atPath: out.appendingPathComponent("x.png").path))

        let catalog = ok(HostCommand(.catalog))
        XCTAssertEqual(catalog.catalog!.variants.map(\.id), ["mac-light", "mac-dark"])
        XCTAssertEqual(catalog.uncovered!.map(\.variant), ["iphone-light", "iphone-dark", "iphone-xxl", "ipad-light", "ipad-dark"])

        let build = HostBuild(tool: "tide-xcode/test", digest: "0123456789abcdef")
        let manifest = try Captures.write(host, to: out, by: build)
        XCTAssertEqual(manifest.host, "macOS")
        let written = try JSONSerialization.jsonObject(with: Data(contentsOf: out.appendingPathComponent("manifest.json"))) as! [String: Any]
        XCTAssertEqual(written["host_build"] as? [String: String], ["tool": "tide-xcode/test", "digest": "0123456789abcdef"])
        XCTAssertEqual(written["host"] as? String, "macOS")
        XCTAssertEqual(Set(manifest.captures.map(\.variant)), ["mac-light", "mac-dark"])
        XCTAssertEqual(manifest.uncovered.map(\.variant), ["iphone-light", "iphone-dark", "iphone-xxl", "ipad-light", "ipad-dark"])
        XCTAssertTrue(manifest.uncovered[0].reason.hasPrefix(phone))
        XCTAssertTrue(manifest.captures.allSatisfy { $0.platform == "Mac" && $0.host == "macOS" && $0.width == 2048 })
        XCTAssertFalse(FileManager.default.fileExists(atPath: out.appendingPathComponent("list-loaded/iphone-light.png").path))

        // A project without iPadOS is owed no iPad capture.
        let declared = try Captures.write(host, to: out.appendingPathComponent("declared"), targets: ["iOS", "macOS"])
        XCTAssertEqual(declared.uncovered.map(\.variant), ["iphone-light", "iphone-dark", "iphone-xxl"])
        XCTAssertEqual(Set(declared.captures.map(\.variant)), ["mac-light", "mac-dark"])
    }

    /// tide-xcode recomputes a project's revision to tell captures of its
    /// sources as they are (ADR 0005): fixtures/revision/revision.txt is the
    /// value both sides must give.
    func testTheRevisionIsTheOneTideXcodeRecomputes() throws {
        let fixture = HostTests.package.deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().appendingPathComponent("fixtures/revision")
        let expected = try String(contentsOf: fixture.appendingPathComponent("revision.txt"), encoding: .utf8)
        XCTAssertEqual(try SceneHost.digest(fixture), expected.trimmingCharacters(in: .whitespacesAndNewlines))
    }

    /// A catalog's words are in the pictures, so one edited is another
    /// revision; what Finder or an editor hides beside the sources is none.
    func testACatalogsEditedValueIsAnotherRevisionAHiddenFileNone() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: dir) }
        func write(_ path: String, _ text: String) throws {
            let file = dir.appendingPathComponent(path)
            try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
            try Data(text.utf8).write(to: file)
        }
        try write("Package.swift", "")
        try write("Sources/Localizable.xcstrings", "Bản nhạc")
        let before = try SceneHost.digest(dir)
        try write("Sources/Localizable.xcstrings", "Các bản nhạc")
        let after = try SceneHost.digest(dir)
        XCTAssertNotEqual(after, before)
        try write("Sources/.DS_Store", "Finder's")
        try write("Sources/.editor/Saved.swift", "let saved = 1")
        XCTAssertEqual(try SceneHost.digest(dir), after)
    }

    /// The same sources reached through a link (a mutation tool's tree,
    /// /tmp for /private/tmp) are the same revision.
    func testTheRevisionIsTheSameThroughALink() throws {
        let fixture = HostTests.package.deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().appendingPathComponent("fixtures/revision")
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        let link = dir.appendingPathComponent("fixtures")
        try FileManager.default.createSymbolicLink(at: link, withDestinationURL: fixture.deletingLastPathComponent())
        XCTAssertEqual(try SceneHost.digest(link.appendingPathComponent("revision")), try SceneHost.digest(fixture))
    }

    func testWhatTheHostCannotDoIsRefusedWithTheFix() {
        ok(HostCommand(.open, session: "a", scenario: "list-loaded"))
        XCTAssertEqual(host.handle(HostCommand(.open, session: "a", scenario: "list-loaded")).error,
                       "session a is open; close it first or pick another name")
        XCTAssertTrue(host.handle(HostCommand(.send, session: "a", action: .string("fly"))).error!.hasPrefix("the action is not one of Tasks's"))
        XCTAssertTrue(host.handle(HostCommand(.variant, session: "a", variant: "watch")).error!.hasPrefix("no variant watch; variants are iphone-light"))
        XCTAssertEqual(host.handle(HostCommand(.capture, session: "a")).error, "this command takes `path`")
        XCTAssertTrue(host.handle(HostCommand(.open, session: "c", scenario: "nope")).error!.hasPrefix("no scenario nope in Tasks"))
    }

    func testAReloadKeepsEverySessionsRunWhenTheStateStillReads() {
        ok(HostCommand(.open, session: "a", scenario: "add-task", finished: true))
        ok(HostCommand(.open, session: "b", scenario: "settings"))
        let before = ok(HostCommand(.inspect, session: "a")).session!
        let report = ok(HostCommand(.reload)).reload!
        XCTAssertNil(report.error)
        XCTAssertEqual(report.sessions, [.init(session: "a", kept: true), .init(session: "b", kept: true)])
        XCTAssertEqual(ok(HostCommand(.inspect, session: "a")).session!, before)
        XCTAssertEqual(ok(HostCommand(.catalog)).catalog!.prototype, "Tasks")
    }

    func testNoSimulatorIsUsedOrEvenStartable() throws {
        ok(HostCommand(.open, session: "a", scenario: "list-loaded"))
        ok(HostCommand(.reload))
        XCTAssertThrowsError(try Command.run(["xcrun", "simctl", "list"])) { error in
            XCTAssertTrue("\(error)".contains("would use a simulator (simctl)"))
        }
        XCTAssertThrowsError(try Command.run(["xcodebuild", "-sdk", "iphonesimulator"]))
        XCTAssertFalse(Command.ran.isEmpty)
        XCTAssertFalse(Command.ran.joined().contains { argument in Command.forbidden.contains { argument.contains($0) } })
        XCTAssertFalse(FileManager.default.fileExists(atPath: HostTests.simulatorLog.path),
                       (try? String(contentsOf: HostTests.simulatorLog, encoding: .utf8)) ?? "")
    }

    /// ADR 0007: the host captures only its own windows, posts no input
    /// event and listens on no socket. Each API that would is named here, and
    /// no source of the host or the scene library may call it.
    func testTheHostNeitherDrivesTheDesktopNorListens() throws {
        let forbidden = [
            "CGEventPost", "CGEvent(", "NSEvent.mouseEvent", "NSEvent.keyEvent", "postEvent", "AXUIElement",
            "CGWindowListCreateImage", "SCScreenshotManager", "SCStream", "screencapture",
            "NWListener", "socket(", "bind(", "listen(", "orderFront", "makeKeyAndOrderFront", "activate(",
        ]
        let sources = HostTests.package.deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("Sources")
        let files = FileManager.default.enumerator(at: sources, includingPropertiesForKeys: nil)!.compactMap { $0 as? URL }.filter { $0.pathExtension == "swift" }
        XCTAssertGreaterThan(files.count, 5)
        for file in files {
            let text = try String(contentsOf: file, encoding: .utf8)
            for name in forbidden { XCTAssertFalse(text.contains(name), "\(file.lastPathComponent) calls \(name)") }
        }
    }

    func testAReplayReadsWhatEachScenarioMeansTheSameEachTime() throws {
        let replay = try Replay.run(host)
        XCTAssertEqual(try Replay.run(host), replay)
        XCTAssertEqual(replay.scenarios.map(\.id), host.module.catalog.scenarios.map(\.id))
        XCTAssertEqual(replay.revision, try SceneHost.digest(HostTests.package))
        let added = replay.scenarios.first { $0.id == "add-task" }!
        XCTAssertEqual(added.failures, [])
        XCTAssertEqual(added.ends, "list")
        XCTAssertTrue(added.elements.contains { $0.role == "row" })
        XCTAssertNotEqual(added.run, replay.scenarios.first { $0.id == "list-loaded" }!.run)
        XCTAssertEqual(host.sessionIDs, [], "every session it opened is closed")
    }

    func testTheMeasurementEditsAnyAppLibraryThroughWhatItsScenesShow() throws {
        let tasks = try EditPlan(HostTests.package, product: "TasksScenes", shown: ["Tasks", "New task", "Add"])
        XCTAssertEqual([tasks.screens.lastPathComponent, tasks.model.lastPathComponent], ["Screens.swift", "Tasks.swift"])
        // An app grown from the starter: its own words, its own state type,
        // its files wherever it keeps them.
        let app = out.appendingPathComponent("Sources/ShelfApp")
        try FileManager.default.createDirectory(at: app.appendingPathComponent("Views"), withIntermediateDirectories: true)
        let model = """
            enum Shelf: Prototype {
                static func screen(of state: Library) -> String { "list" }
            }
            let add = SemanticItem("add", role: "button", label: "Add Book")
            public struct Library: Codable, Equatable {
                public var books: [String]
            }

            """
        try model.write(to: app.appendingPathComponent("Shelf.swift"), atomically: true, encoding: .utf8)
        XCTAssertThrowsError(try EditPlan(out, product: "ShelfScenes", shown: ["Library", "Add Book"])) { error in
            XCTAssertTrue("\(error)".contains("it needs a view writing one of the labels its first list scenario shows (`Library`, `Add Book`)"), "\(error)")
        }
        let view = "Button(\"Add Book\") { }\n.navigationTitle(\"Library\")\n"
        try view.write(to: app.appendingPathComponent("Views/Shelves.swift"), atomically: true, encoding: .utf8)
        let shelf = try EditPlan(out, product: "ShelfScenes", shown: ["Library", "Add Book"])
        XCTAssertEqual([shelf.screens.lastPathComponent, shelf.model.lastPathComponent], ["Shelves.swift", "Shelf.swift"])
        XCTAssertEqual(shelf.label, "navigationTitle(\"Library\"")
        try shelf.view(1)()
        XCTAssertEqual(try String(contentsOf: shelf.screens, encoding: .utf8), "Button(\"Add Book\") { }\n.navigationTitle(\"Library 2\")\n")
        try shelf.compatible()
        XCTAssertTrue(try String(contentsOf: shelf.model, encoding: .utf8)
            .contains("public struct Library: Codable, Equatable {\n    public var measuredNote: String?\n    public var books"))
        shelf.restore()
        XCTAssertEqual(try String(contentsOf: shelf.screens, encoding: .utf8), view)
        XCTAssertEqual(try String(contentsOf: shelf.model, encoding: .utf8), model)
    }

    func testTheMeasurementsFramesLiveInADirectoryOfTheirOwnRemovedWhateverTheEnd() throws {
        struct Failed: Error {}
        var seen: [URL] = []
        let kept = try Measure.withFrames { frames in
            seen.append(frames)
            try Data([0x89]).write(to: frames.appendingPathComponent("cold.png"))
            return frames
        }
        XCTAssertThrowsError(try Measure.withFrames { frames -> Void in
            seen.append(frames)
            try Data([0x89]).write(to: frames.appendingPathComponent("cold.png"))
            throw Failed()
        })
        XCTAssertEqual(seen.count, 2)
        XCTAssertNotEqual(seen[0], seen[1])
        XCTAssertEqual(kept, seen[0])
        for frames in seen { XCTAssertFalse(FileManager.default.fileExists(atPath: frames.path), frames.path) }
    }

    func testMeasurementStatisticsAreNearestRank() {
        let stats = Measure.Stats((1...20).map(Double.init), failures: 1)
        XCTAssertEqual([stats.median, stats.p95, stats.min, stats.max], [10, 19, 1, 20])
        XCTAssertEqual(stats.count, 20)
        XCTAssertEqual(Measure.Stats([]).p95, 0)
    }

    func testAMeasureMeetsItsBudgetOnlyWhenItsP95IsWithinItAndNothingFailed() {
        XCTAssertTrue(Measure.Stats([40, 60]).meets(100))
        XCTAssertTrue(Measure.Stats([100]).meets(100))
        XCTAssertFalse(Measure.Stats([40, 160]).meets(100))
        XCTAssertFalse(Measure.Stats([40], failures: 1).meets(100))
        XCTAssertFalse(Measure.Stats([]).meets(100))
    }

    /// The evidence's fields the taste rules read, each from the drawn
    /// window: the prominent action, a heading, the toolbar, the sidebar and
    /// a pushed level's back button, every element's frame in the window's
    /// points.
    func testEachCaptureCarriesTheElementsTheTasteRulesRead() {
        func elements(_ scenario: String) -> [Element] {
            ok(HostCommand(.open, session: scenario, scenario: scenario, finished: true))
            return capture(scenario, scenario).elements
        }
        let failure = elements("list-failure"), list = elements("list-loaded")
        assertTasteFields(failure: failure, list: list, detail: elements("detail"))
        let toolbar = failure.first { $0.id == "toolbar" }
        XCTAssertEqual(toolbar.map { [$0.frame[0], $0.frame[1], $0.frame[2]] }, [0, 0, 1024], "the window's toolbar, across its top: \(failure)")
        let title = failure.first { $0.id == "navigation-title" }
        XCTAssertEqual(title.map { [$0.text, $0.role] }, [Optional("Tasks"), Optional("text")],
                       "the window's title, as the drawn text the `localized` rule reads: \(failure)")
        let settings = failure.first { $0.role == "button" && $0.label == "Settings" }
        if let settings, let toolbar {
            XCTAssertTrue(settings.frame[1] >= toolbar.frame[1] && settings.frame[1] + settings.frame[3] <= toolbar.frame[1] + toolbar.frame[3],
                          "the toolbar's action lies in it: \(failure)")
        } else {
            XCTFail("no Settings button: \(failure)")
        }
        XCTAssertNil(list.first { $0.role == "sidebar" }, "no split view")
        let split = elements("list-sidebar")
        let sidebar = split.first { $0.role == "sidebar" }
        XCTAssertEqual(sidebar.map { [$0.frame[0], $0.frame[1]] }, [0, 0], "the leading column: \(split)")
        XCTAssertLessThan(sidebar?.frame[2] ?? 1024, 512)
        XCTAssertNotNil(sidebar?.background)
    }
}

/// What both hosts read alike of Tasks' list failed, its list loaded with
/// no draft and a task opened: the `.borderedProminent` retry prominent,
/// the disabled `Add` neither, a container's background, every frame
/// `[x, y, width, height]`, the header trait a heading, and one back
/// button, on the pushed level alone.
func assertTasteFields(failure: [Element], list: [Element], detail: [Element], file: StaticString = #filePath, line: UInt = #line) {
    func one(_ found: [Element], _ id: String) -> Element? { found.first { $0.id == id } }
    XCTAssertEqual(one(failure, "tasks.retry")?.prominent, true, "`.borderedProminent`: \(failure)", file: file, line: line)
    XCTAssertEqual(one(list, "tasks.add").map { [$0.prominent, $0.enabled] }, [false, false], "disabled with no draft: \(list)", file: file, line: line)
    XCTAssertTrue((failure + list + detail).allSatisfy { $0.frame.count == 4 && $0.frame[2] > 0 && $0.frame[3] > 0 }, file: file, line: line)
    XCTAssertNotNil(list.first { $0.role == "container" && $0.background != nil }, "\(list)", file: file, line: line)
    XCTAssertEqual(one(detail, "detail.title")?.heading, true, "the header trait: \(detail)", file: file, line: line)
    XCTAssertEqual(one(detail, "detail.toggle")?.heading, false, file: file, line: line)
    XCTAssertEqual(detail.filter { $0.role == "back" }.count, 1, "the pushed level's back button: \(detail)", file: file, line: line)
    XCTAssertNil(list.first { $0.role == "back" }, "none at the root", file: file, line: line)
}

/// A PNG's pixels, sRGB, read in points of a 2x capture.
struct Pixels {
    struct RGB { var red, green, blue: Double }
    let width: Int, height: Int
    private let bytes: [UInt8]

    init(_ path: String) throws {
        guard let source = CGImageSourceCreateWithURL(URL(fileURLWithPath: path) as CFURL, nil),
              let image = CGImageSourceCreateImageAtIndex(source, 0, nil) else { throw HostError.refused("no image at \(path)") }
        (width, height) = (image.width, image.height)
        var bytes = [UInt8](repeating: 0, count: width * height * 4)
        let context = CGContext(data: &bytes, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
                                space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        self.bytes = bytes
    }

    /// Every pixel of the rectangle in points, from the top left.
    func within(x: Double, y: Double, width: Double, height: Double) -> [RGB] {
        var found: [RGB] = []
        for row in Int(y * 2)..<Int((y + height) * 2) where row >= 0 && row < self.height {
            for column in Int(x * 2)..<Int((x + width) * 2) where column >= 0 && column < self.width {
                let at = (row * self.width + column) * 4
                found.append(RGB(red: Double(bytes[at]) / 255, green: Double(bytes[at + 1]) / 255, blue: Double(bytes[at + 2]) / 255))
            }
        }
        return found
    }

    /// Whether `other` is the same frame: Liquid Glass settles by a level
    /// or two of 255 in the first second its window shows (ADR 0036), so
    /// two frames of one screen may have two digests. A selected row's grey
    /// is over 100 from its accent.
    func same(as other: Pixels) -> Bool {
        bytes.count == other.bytes.count && zip(bytes, other.bytes).allSatisfy { abs(Int($0) - Int($1)) <= 3 }
    }
}

/// A library whose one screen is a thread of bubbles, each with an italic
/// caption under it, in a stack under a toolbar, opened at its foot.
private func renderThread(_ view: UnsafeMutableRawPointer?, _ request: UnsafePointer<CChar>) -> UnsafeMutableRawPointer? {
    MainActor.assumeIsolated {
        let variant = try! JSONDecoder().decode(RenderRequest.self, from: Data(String(cString: request).utf8)).variant
        let (ground, accent) = (Color(red: 0x1E / 255, green: 0x1E / 255, blue: 0x1E / 255), Color(red: 0xA8 / 255, green: 0x45 / 255, blue: 0x2A / 255))
        let secondary = Color(red: 0xAE / 255, green: 0xAE / 255, blue: 0xB2 / 255)
        let root = AnyView(NavigationStack {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 24) {
                    ForEach(0..<9, id: \.self) { turn in
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                Spacer(minLength: 0)
                                Button {} label: {
                                    Text(verbatim: "What did you cook on Sundays, turn \(turn)?").font(.subheadline).foregroundStyle(.white).padding(12)
                                        .background(accent, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                                }.buttonStyle(.plain)
                            }
                            Text(verbatim: "Not asked yet").font(.caption).italic().foregroundStyle(secondary)
                                .frame(maxWidth: .infinity, alignment: .trailing)
                        }
                    }
                }
                .padding(24).frame(maxWidth: 520).frame(maxWidth: .infinity)
            }
            .defaultScrollAnchor(.bottom)
            .background(ground)
            .navigationTitle("Grandma")
            .toolbar { ToolbarItem { Button("Ask a Question", systemImage: "plus") {} } }
        }
        .variant(variant))
        let hosting = view.map { Unmanaged<NSHostingView<AnyView>>.fromOpaque($0).takeUnretainedValue() } ?? NSHostingView(rootView: root)
        hosting.rootView = root
        if hosting.window == nil { hosting.frame = NSRect(x: 0, y: 0, width: variant.width, height: variant.height) }
        return Unmanaged.passRetained(hosting).toOpaque()
    }
}

/// A library whose one screen's title is `titled`'s "Cancel".
nonisolated(unsafe) private var titled = Bundle.main
private func describeTitled() -> UnsafeMutablePointer<CChar> {
    let catalog = ModuleABITests.fixtures.appendingPathComponent("abi-\(Catalog.abi)/catalog.json")
    return strdup(try! String(contentsOf: catalog, encoding: .utf8))!
}
private func renderTitled(_ view: UnsafeMutableRawPointer?, _ request: UnsafePointer<CChar>) -> UnsafeMutableRawPointer? {
    MainActor.assumeIsolated {
        let variant = try! JSONDecoder().decode(RenderRequest.self, from: Data(String(cString: request).utf8)).variant
        let root = AnyView(NavigationStack {
            Text("Cancel", bundle: titled).navigationTitle(Text("Cancel", bundle: titled)).toolbar { Button("Settings") {} }
        }
        .variant(variant))
        let hosting = view.map { Unmanaged<NSHostingView<AnyView>>.fromOpaque($0).takeUnretainedValue() } ?? NSHostingView(rootView: root)
        hosting.rootView = root
        return Unmanaged.passRetained(hosting).toOpaque()
    }
}

extension Element {
    /// Cut short or broken inside a word: either fault of words that do
    /// not fit their width.
    var misfits: Bool { truncated || broken == true }
}
