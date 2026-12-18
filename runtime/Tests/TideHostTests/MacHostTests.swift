import Foundation
import TideScene
import XCTest

@testable import TideHost

/// `captures` on the macOS host drawing in a process of its own, the real
/// `tide-host draw` on the reference prototype, stopped or ended mid-run.
@MainActor
final class MacHostTests: XCTestCase {
    /// In an inspector the system draws a grouped Form's Status header
    /// small and faint. Read its ink on the inspector's own background.
    func testTheStartersStatusReadsInAMacInspector() throws {
        let out = IOSHostTests.scratch
        defer { try? FileManager.default.removeItem(at: out) }
        let copy = try IOSHostTests.copyWithDetailInspector()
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
        func relaunched() throws -> Relaunch? {
            host.patience = patience
            return try host.relaunched()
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
