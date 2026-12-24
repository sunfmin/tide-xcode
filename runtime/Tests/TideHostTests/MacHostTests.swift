import Foundation
import TideScene
import XCTest

@testable import TideHost

/// `captures` on the macOS host drawing in a process of its own, the real
/// `tide-host draw` on the reference prototype, stopped or ended mid-run.
@MainActor
final class MacHostTests: XCTestCase {
    /// The build directory of an unedited copy of the starter, where every
    /// copy stands (`IOSHostTests.copy`), built once for the whole case from
    /// a clone of the starter's own build.
    private static let copysBuild = Result {
        let starter = IOSHost.runtimePackage.deletingLastPathComponent().appendingPathComponent("templates/app")
        _ = try Builder(package: starter, product: "TideStarterScenes").build()
        let copy = try IOSHostTests.copy(of: starter)
        try clone(starter.appendingPathComponent(".build"), to: copy.appendingPathComponent(".build"))
        _ = try Builder(package: copy, product: "TideStarterScenes").build()
        try clone(copy.appendingPathComponent(".build"), to: kept)
    }
    private static let kept = FileManager.default.temporaryDirectory.appendingPathComponent("tide-mac-host-build-\(UUID().uuidString)")

    override class func tearDown() { try? FileManager.default.removeItem(at: kept) }

    /// APFS's clone of the directory `from` at `to`, where nothing is yet.
    nonisolated static func clone(_ from: URL, to: URL) throws {
        try FileManager.default.createDirectory(at: to.deletingLastPathComponent(), withIntermediateDirectories: true)
        let cloned = try Command.run(["cp", "-cR", from.path, to.path])
        guard cloned.status == 0 else { throw HostError.build(cloned.output) }
    }

    /// The copy of the starter `copy` makes, given the build of an unedited
    /// one: what the test edits is built, and what needs it, no more.
    private static func built(_ copy: @autoclosure () throws -> URL) throws -> URL {
        try copysBuild.get()
        let copy = try copy()
        try clone(kept, to: copy.appendingPathComponent(".build"))
        return copy
    }

    /// `scenario`'s start, no step taken, drawn by `host` as `store`.
    static func start(_ host: any Hosting, _ scenario: String, _ store: Variant, to path: URL) throws -> Capture {
        var open = HostCommand(.open, session: "start", scenario: scenario)
        open.store = store
        let opened = host.handle(open)
        XCTAssertNil(opened.error)
        defer { _ = host.handle(HostCommand(.close, session: "start")) }
        return try XCTUnwrap(host.handle(HostCommand(.capture, session: "start", path: path.path)).capture)
    }

    /// Every scenario of the starter, unedited, passes on the Mac: its
    /// capture shows all it expects, and a new project owes no correction
    /// before its first review. Each of its fields has its name once, a
    /// capability screen's too.
    func testEveryScenarioOfTheStarterPassesOnTheMac() throws {
        let out = IOSHostTests.scratch
        defer { try? FileManager.default.removeItem(at: out) }
        let copy = try Self.built(IOSHostTests.copy(of: IOSHost.runtimePackage.deletingLastPathComponent().appendingPathComponent("templates/app")))
        let executable = Bundle(for: MacHostTests.self).bundleURL.deletingLastPathComponent().appendingPathComponent("tide-host")
        let host = try MacHost(Builder(package: copy, product: "TideStarterScenes"), executable: executable,
                               scratch: out.appendingPathComponent("scratch"))
        defer { host.close() }
        let mac = Variant("mac", platform: "Mac", width: 880, height: 560)
        let captures = try host.catalog.scenarios.map {
            try Captures.capture(host, $0.id, store: mac, to: out.appendingPathComponent("\($0.id).png").path)
        }
        XCTAssertTrue(captures.contains { $0.scenario == "detail" })
        XCTAssertEqual(Captures.failing(host.catalog, captures), [:])
        let support = try MacHost(Builder(package: copy, product: "TideStarterSupportScenes"), executable: executable,
                                  scratch: out.appendingPathComponent("support"))
        defer { support.close() }
        let writing = try Self.start(support, "support-success", mac, to: out.appendingPathComponent("support.png"))
        let fields = (captures + [writing]).flatMap(\.elements).filter { $0.role == "text_field" }
        XCTAssertEqual(Set(fields.map(\.label)), ["Title", "Note", "Your message"])
    }

    /// In an inspector the system draws a grouped Form's Status header
    /// small and faint. Read its ink on the inspector's own background.
    func testTheStartersStatusReadsInAMacInspector() throws {
        let out = IOSHostTests.scratch
        defer { try? FileManager.default.removeItem(at: out) }
        let copy = try Self.built(IOSHostTests.copyWithDetailInspector())
        let executable = Bundle(for: MacHostTests.self).bundleURL.deletingLastPathComponent().appendingPathComponent("tide-host")
        let host = try MacHost(Builder(package: copy, product: "TideStarterScenes"), executable: executable,
                               scratch: out.appendingPathComponent("scratch"))
        defer { host.close() }
        for dark in [false, true] {
            let mac = Variant("mac", platform: "Mac", width: 880, height: 560, dark: dark)
            let shown = try Captures.capture(host, "detail", store: mac, to: out.appendingPathComponent("detail.png").path).elements
            let status = try XCTUnwrap(shown.first { $0.text == "Status" })
            func rgb(_ color: String?) throws -> UInt32 { try XCTUnwrap(color.flatMap { UInt32($0.dropFirst(), radix: 16) }) }
            let contrast = try TideHost.Pixels.contrast(rgb(status.foreground), rgb(status.background))
            XCTAssertGreaterThanOrEqual(contrast, 4.5, "\(status)")
            let edit = try XCTUnwrap(shown.first { $0.id == "detail.edit" })
            let delete = try XCTUnwrap(shown.first { $0.id == "detail.delete" })
            XCTAssertEqual(edit.frame[3], delete.frame[3], "the same native height as Delete")
        }
    }

    /// A scenario scrolled to the note of the starter's item, opened in an
    /// inspector whose grouped Form follows `.scrolls(_:)`, as a QA trial's
    /// app laid it out on 2026-12-20: the Mac draws the Form scrolled, its
    /// capture holds the note and says what lies above it, and the scenario
    /// passes. A Mac Form scrolls to no ID given to an if/else, which the
    /// starter's note was. What it scrolled under the window's toolbar is
    /// blurred and veiled there, light and dark, as in a live window
    /// (`screencapture -l`, macOS 27.3, reads the band within 2 levels of
    /// 255), never read through it.
    func testAScrollTargetInAMacInspectorsFormIsScrolledTo() throws {
        let out = IOSHostTests.scratch
        defer { try? FileManager.default.removeItem(at: out) }
        let copy = try Self.built(IOSHostTests.copyWithDetailInspector())
        func edit(_ file: String, _ old: String, _ new: String) throws {
            let url = copy.appendingPathComponent("Sources/TideStarterApp/\(file)")
            let text = try String(contentsOf: url, encoding: .utf8)
            XCTAssertTrue(text.contains(old), old)
            try text.replacingOccurrences(of: old, with: new).write(to: url, atomically: true, encoding: .utf8)
        }
        // Beside it a grid that holds more than the window, more than the Form does, as the trial's.
        try edit("Screens.swift", "NavigationStack { Color.white }", "NavigationStack { ScrollView { Color.white.frame(height: 2000) } }")
        // The inspector's button in the window's toolbar, as `help layout`'s `wide` has it.
        try edit("Screens.swift", "                    .inspectorColumnWidth(380)\n            }", """
                            .inspectorColumnWidth(380)
                    }
                    .toolbar { ToolbarItem(placement: .primaryAction) { Button {} label: { Image(systemName: "sidebar.trailing") } } }
        """)
        // A drawing over its rows, as the trial's piece is: more than the window holds.
        try edit("Screens.swift", "                Section {\n                    doneness(item)", "                Section { Color.clear.frame(height: 400) }\n                Section {\n                    doneness(item)")
        let executable = Bundle(for: MacHostTests.self).bundleURL.deletingLastPathComponent().appendingPathComponent("tide-host")
        let host = try MacHost(Builder(package: copy, product: "TideStarterScenes"), executable: executable,
                               scratch: out.appendingPathComponent("scratch"))
        defer { host.close() }
        let mac = Variant("mac", platform: "Mac", width: 880, height: 560)
        let top = try Captures.capture(host, "detail", store: mac, to: out.appendingPathComponent("detail.png").path)
        let end = try Captures.capture(host, "detail-end", store: mac, to: out.appendingPathComponent("detail-end.png").path)
        XCTAssertEqual(top.beyond?.above, 0, "the inspector's Form at its top: \(String(describing: top.beyond))")
        XCTAssertTrue(top.past?.contains("detail.note") == true, "the note laid out below the top's frame: \(String(describing: top.past))")
        XCTAssertGreaterThan(try XCTUnwrap(end.beyond, "the Form holds more than the window").above, 0)
        XCTAssertTrue(end.elements.contains { $0.id == "detail.note" }, "\(end.elements.compactMap(\.id))")
        XCTAssertEqual(Captures.failing(host.catalog, [end]), [:])
        for dark in [false, true] {
            let path = out.appendingPathComponent("band-\(dark).png").path
            _ = try Captures.capture(host, "detail-end", store: Variant("mac", platform: "Mac", width: 880, height: 560, dark: dark), to: path)
            let pixels = try Pixels(path)
            // The spread of brightness over the note's lines, the button at their right left out.
            func spread(_ top: Double, _ height: Double) -> Double {
                let greens = pixels.within(x: 520, y: top, width: 250, height: height).map(\.green)
                return (greens.max() ?? 0) - (greens.min() ?? 0)
            }
            XCTAssertLessThan(spread(2, 48), 0.1, "dark \(dark): the note is read through the toolbar")
            XCTAssertGreaterThan(spread(80, 200), 0.6, "dark \(dark): the note is not drawn below the toolbar")
        }
    }

    /// A scene that crashes its host, the starter's opened item: the log
    /// marks each crash as it comes, with its scenario, variant and Swift's
    /// own words, by no report of macOS's, which may write none; it is drawn
    /// once more and no more, and the second crash is said to be the app's,
    /// at its own frame. Another scenario crashing alike is not drawn again,
    /// and the list, which does not, is drawn. A view that recurses until its
    /// stack is full, the starter's editor, is named too.
    func testASceneThatCrashesIsMarkedAtOnceAndDrawnOnceMore() throws {
        let out = IOSHostTests.scratch
        defer { try? FileManager.default.removeItem(at: out) }
        let copy = try Self.built(IOSHostTests.copy(of: IOSHost.runtimePackage.deletingLastPathComponent().appendingPathComponent("templates/app")))
        let screens = copy.appendingPathComponent("Sources/TideStarterApp/Screens.swift")
        let text = try String(contentsOf: screens, encoding: .utf8)
        let row = "                Section {\n                    doneness(item)"
        XCTAssertTrue(text.contains(row), row)
        let field = "                    field(\"Title\", draft.title)"
        XCTAssertTrue(text.contains(field), field)
        try (text.replacingOccurrences(of: row, with: "                let _: Int = { () -> Int in fatalError(\"drawn to crash\") }()\n" + row)
            .replacingOccurrences(of: field, with: "                    let _: Int = endless(1)\n" + field)
            + "\nprivate func endless(_ depth: Int) -> Int { depth == 0 ? 0 : endless(depth + 1) + 1 }\n")
            .write(to: screens, atomically: true, encoding: .utf8)
        let executable = Bundle(for: MacHostTests.self).bundleURL.deletingLastPathComponent().appendingPathComponent("tide-host")
        let host = try MacHost(Builder(package: copy, product: "TideStarterScenes"), executable: executable,
                               scratch: out.appendingPathComponent("scratch"))
        defer { host.close() }
        let mac = Variant("mac", platform: "Mac", width: 880, height: 560)
        var log: [String] = []
        let manifest = try Captures.write(host, to: out, variants: [mac], scenarios: ["list-loaded", "detail", "detail-end", "new-item"], log: { log.append($0) })
        let crashes = log.compactMap { (try? JSONSerialization.jsonObject(with: Data($0.utf8)) as? [String: Any])?["crash"] as? String }
        let said = log.joined(separator: "\n")
        XCTAssertEqual(manifest.captures.map(\.scenario), ["list-loaded"], said)
        XCTAssertEqual(Set(manifest.crashed.keys), ["detail", "detail-end", "new-item"], said)
        XCTAssertEqual(crashes.count, 5, "new-item and detail twice, detail-end once: \(said)")
        guard crashes.count == 5 else { return }
        for (crash, scenario) in zip(crashes[2...], ["detail", "detail", "detail-end"]) {
            XCTAssertTrue(crash.hasPrefix("scenario \(scenario), variant mac, Mac: crashed the macOS host"), crash)
            XCTAssertTrue(crash.contains("EXC_BREAKPOINT (SIGTRAP); ") && crash.contains("Screens.swift:") && crash.contains("Fatal error: drawn to crash"), crash)
            XCTAssertFalse(crash.contains("report: "), crash)
        }
        XCTAssertTrue(crashes[2].contains("drawing it once more"), crashes[2])
        for blamed in [crashes[3], crashes[4], manifest.crashed["detail"] ?? ""] {
            XCTAssertNotNil(blamed.range(of: "the crash is the app's, at `[^`]*ItemDetailScreen\\.body", options: .regularExpression), blamed)
        }
        XCTAssertNotNil(crashes[1].range(of: "the crash is the app's, at `endless[^`]*`[^;]*; EXC_BAD_ACCESS", options: .regularExpression), crashes[1])
    }

    /// The composer `tide-xcode help screens` gives a conversation, compiled
    /// as printed into the starter: its field has a name VoiceOver reads, in
    /// the variant's language as its prompt is, and is the Mac's 20 pt tall,
    /// where SwiftUI's plain field in a pill is its line and has none.
    func testTheHelpsComposerFieldIsNamedInTheVariantsLanguageAndTheMacsTarget() throws {
        let out = IOSHostTests.scratch
        defer { try? FileManager.default.removeItem(at: out) }
        let copy = try Self.built(IOSHostTests.copyWithHelpsComposer())
        let executable = Bundle(for: MacHostTests.self).bundleURL.deletingLastPathComponent().appendingPathComponent("tide-host")
        let host = try MacHost(Builder(package: copy, product: "TideStarterScenes"), executable: executable,
                               scratch: out.appendingPathComponent("scratch"))
        defer { host.close() }
        for (locale, reply, send) in [("en", "Reply", "Send"), ("zh-Hans", "回复", "发送")] {
            let mac = Variant("mac-\(locale)", platform: "Mac", width: 880, height: 560, locale: locale)
            let shown = try Captures.capture(host, "detail", store: mac, to: out.appendingPathComponent("\(locale).png").path).elements
            let field = try XCTUnwrap(shown.first { $0.id == "detail.reply" }, "\(shown)")
            XCTAssertEqual([field.role, field.label], ["text_field", reply])
            XCTAssertGreaterThanOrEqual(field.frame[3], 20, "\(field)")
            XCTAssertEqual(shown.first { $0.id == "detail.send" }?.label, send)
            let bare = try XCTUnwrap(shown.first { $0.id == "bare" }, "\(shown)")
            XCTAssertNil(bare.label, "the help says SwiftUI's has no name: \(bare)")
            XCTAssertLessThan(bare.frame[3], 20, "the help says SwiftUI's is its line: \(bare)")
        }
    }

    /// `host` on its first three scenarios, with `before` told of each
    /// command just before it is given. A launch has its whole patience back,
    /// whatever `before` left of it.
    final class Meddled: Hosting {
        let host: MacHost
        let before: (HostCommand, MacHost) -> Void
        let catalog: Catalog
        private let patience: TimeInterval
        init(_ host: MacHost, _ before: @escaping (HostCommand, MacHost) -> Void) {
            (self.host, self.before, patience) = (host, before, host.patience)
            var few = host.catalog
            few.scenarios = Array(few.scenarios.prefix(3))
            catalog = few
        }
        var platform: HostPlatform { host.platform }
        var revision: String { host.revision }
        func handle(_ command: HostCommand) -> HostReply {
            before(command, host)
            return host.handle(command)
        }
        func watch(_ changed: @escaping @MainActor (ReloadReport) -> Void) {}
        var stopped: Stop? { host.stopped }
        func relaunch() throws {
            host.patience = patience
            try host.relaunch()
        }
    }

    /// One session that never answers, its process stopped at each `open`
    /// of it, costs itself alone; one whose process another ends (SIGTERM,
    /// as a memory guard sends) is drawn again and costs nothing.
    func testASessionThatNeverAnswersCostsItselfAndAnEndedProcessNothing() throws {
        let out = FileManager.default.temporaryDirectory.appendingPathComponent("tide-mac-host-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: out) }
        let executable = Bundle(for: MacHostTests.self).bundleURL.deletingLastPathComponent().appendingPathComponent("tide-host")
        let host = try MacHost(Builder(package: HostTests.package, product: "TasksScenes"), executable: executable,
                               scratch: out.appendingPathComponent("scratch"))
        defer { host.close() }
        let scenarios = host.catalog.scenarios.prefix(3).map(\.id)
        let (silent, ended) = ("capture-\(scenarios[0])-mac-dark", "capture-\(scenarios[1])-mac-light")
        var toEnd = true
        let meddled = Meddled(host) { command, host in
            guard command.command == .open else { return }
            if command.session == silent {
                kill(host.pid, SIGSTOP)
                // Stopped, it never answers: no need to wait longer.
                host.patience = 1
            }
            if command.session == ended, toEnd {
                toEnd = false
                kill(host.pid, SIGTERM)
            }
        }
        var log: [String] = []
        let manifest = try Captures.write(meddled, to: out, log: { log.append($0) })
        let said = log.joined(separator: "\n")
        let owed = scenarios.flatMap { ["\($0)/mac-light", "\($0)/mac-dark"] }.filter { $0 != "\(scenarios[0])/mac-dark" }
        XCTAssertEqual(manifest.captures.map { "\($0.scenario)/\($0.variant)" }, owed, said)
        for capture in manifest.captures { XCTAssertTrue(FileManager.default.fileExists(atPath: capture.path), capture.path) }
        XCTAssertEqual(Array(manifest.crashed.keys), [scenarios[0]], said)
        XCTAssertTrue(manifest.crashed[scenarios[0]]?.contains("session \(silent)") == true, said)
        XCTAssertTrue(manifest.crashed[scenarios[0]]?.contains("did not answer within 1 s") == true, said)
        XCTAssertTrue(said.contains("ended by signal 15"), said)
    }

    /// A capture has the lines of the app a person opens in its language: a
    /// person's words and a date's alike, which no view around them is given
    /// it for. A language whose line is English's is drawn in the process
    /// English is, so no pixel of it changes; and so is English after another.
    func testAMacCapturesLinesAreThoseOfAnAppLaunchedInItsLanguage() throws {
        let out = IOSHostTests.scratch.appendingPathComponent("lines")
        defer { try? FileManager.default.removeItem(at: IOSHostTests.scratch) }
        let executable = Bundle(for: MacHostTests.self).bundleURL.deletingLastPathComponent().appendingPathComponent("tide-host")
        let host = try MacHost(Builder(package: HostTests.package, product: "TasksScenes"), executable: executable, scratch: out.appendingPathComponent("scratch"))
        defer { host.close() }
        func drawn(_ scenario: String, _ locale: String) throws -> Capture {
            let mac = Variant("mac", platform: "Mac", width: 880, height: 560, locale: locale)
            return try Captures.capture(host, scenario, store: mac, to: out.appendingPathComponent("\(scenario)-\(locale).png").path)
        }
        func height(_ capture: Capture, _ id: String) -> Double? { capture.elements.first { $0.id == id }?.frame[3] }
        let first = try drawn("detail", "en"), english = host.pid
        for locale in ["he", "ru", "zh-Hans", "ja"] {
            XCTAssertEqual(height(try drawn("detail", locale), "detail.title"), 21, locale)
            XCTAssertEqual(host.pid, english, locale)
        }
        // As `Text`s of those styles are in an app launched `-AppleLanguages`.
        for (locale, title, due) in [("ar", 23.0, 18.0), ("hi", 26, 19), ("km", 29, 21), ("vi", 23, 18)] {
            XCTAssertEqual(height(try drawn("detail", locale), "detail.title"), title, locale)
            XCTAssertEqual(height(try drawn("compose", locale), "compose.due"), due, locale)
            XCTAssertEqual(try drawn("detail", locale).approximations.filter { $0.contains("the line of the host's language") }, [], locale)
        }
        XCTAssertEqual(try drawn("detail", "en").sha256, first.sha256)
    }

    /// Nastaliq's strokes rise and hang past the system's line: in the
    /// starter in Urdu each word's are in its own box, a button's too.
    func testNastaliqsStrokesAreInTheirWordsBoxesInTheStarterOnTheMac() throws {
        defer { try? FileManager.default.removeItem(at: IOSHostTests.scratch) }
        let copy = try Self.built(IOSHostTests.copyInNastaliq())
        let executable = Bundle(for: MacHostTests.self).bundleURL.deletingLastPathComponent().appendingPathComponent("tide-host")
        let host = try MacHost(Builder(package: copy, product: "TideStarterScenes"), executable: executable,
                               scratch: IOSHostTests.scratch.appendingPathComponent("scratch"))
        defer { host.close() }
        let out = URL(fileURLWithPath: ProcessInfo.processInfo.environment["TIDE_KEEP_FRAMES"] ?? IOSHostTests.scratch.path)
        for scenario in ["list-loaded", "list-failure", "detail", "new-item"] {
            let mac = Variant("mac", platform: "Mac", width: 880, height: 560, locale: "ur")
            let capture = try Captures.capture(host, scenario, store: mac, to: out.appendingPathComponent("mac-\(scenario).png").path)
            XCTAssertEqual(try IOSHostTests.crossed(capture), [])
        }
    }

    /// `tide-host captures`, as tide-xcode runs it, draws in a `tide-host
    /// draw` of its own: that process ended mid-run costs no capture. Its
    /// stderr marks the build, then the drawing to the last capture.
    func testTheCapturesCommandOutlivesItsDrawingProcess() throws {
        let out = FileManager.default.temporaryDirectory.appendingPathComponent("tide-mac-captures-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: out) }
        try FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)
        let variants = out.appendingPathComponent("variants.json")
        try JSONEncoder().encode([Variant("mac-light", platform: "Mac", width: 800, height: 600)]).write(to: variants)
        let process = Process()
        process.executableURL = Bundle(for: MacHostTests.self).bundleURL.deletingLastPathComponent().appendingPathComponent("tide-host")
        process.arguments = ["captures", "--package", HostTests.package.path, "--product", "TasksScenes", "--variants", variants.path, "--out", out.path]
        process.standardOutput = FileHandle.nullDevice
        let log = out.appendingPathComponent("log")
        try Data().write(to: log)
        process.standardError = try FileHandle(forWritingTo: log)
        try process.run()
        defer { if process.isRunning { process.terminate() } }
        func drawn() -> Bool {
            FileManager.default.enumerator(at: out, includingPropertiesForKeys: nil)?.contains { ($0 as? URL)?.pathExtension == "png" } == true
        }
        while process.isRunning, !drawn() { usleep(20_000) }
        let drawing = try Command.run(["pgrep", "-P", "\(process.processIdentifier)", "-f", "tide-host draw"]).output
        let pid = try XCTUnwrap(Int32(drawing.trimmingCharacters(in: .whitespacesAndNewlines)), "no process of its own draws: \(drawing)")
        kill(pid, SIGTERM)
        process.waitUntilExit()
        XCTAssertEqual(process.terminationStatus, 0)
        for maker in [pid, process.processIdentifier] {
            let left = FileManager.default.temporaryDirectory.appendingPathComponent("tide-hosts-\(getuid())/\(maker)")
            XCTAssertFalse(FileManager.default.fileExists(atPath: left.path), left.path)
        }
        let manifest = try JSONDecoder().decode(Captures.Manifest.self, from: Data(contentsOf: out.appendingPathComponent("manifest.json")))
        XCTAssertGreaterThan(manifest.captures.count, 1)
        XCTAssertEqual(manifest.crashed, [:])
        let marks = try String(contentsOf: log, encoding: .utf8).split(separator: "\n").compactMap { try? JSONDecoder().decode(Mark.self, from: Data($0.utf8)) }
        XCTAssertEqual(marks.first.map { [$0.phase.rawValue, $0.of] }, ["build", "TasksScenes"])
        XCTAssertTrue(marks.dropFirst().allSatisfy { $0.phase == .draw }, "\(marks)")
        XCTAssertEqual(marks.map(\.at), marks.map(\.at).sorted())
        XCTAssertEqual([marks.last?.drawn, marks.last?.total], [manifest.captures.count, manifest.captures.count])
    }
}
