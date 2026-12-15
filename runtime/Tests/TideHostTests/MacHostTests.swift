import Foundation
import TideScene
import XCTest

@testable import TideHost

/// `captures` on the macOS host drawing in a process of its own, the real
/// `tide-host draw` on the reference prototype, stopped or ended mid-run.
@MainActor
final class MacHostTests: XCTestCase {
    /// `host`, with `before` told of each command just before it is given.
    final class Meddled: Hosting {
        let host: MacHost
        let before: (HostCommand, MacHost) -> Void
        init(_ host: MacHost, _ before: @escaping (HostCommand, MacHost) -> Void) { (self.host, self.before) = (host, before) }
        var platform: HostPlatform { host.platform }
        var catalog: Catalog { host.catalog }
        var revision: String { host.revision }
        func handle(_ command: HostCommand) -> HostReply {
            before(command, host)
            return host.handle(command)
        }
        func watch(_ changed: @escaping @MainActor (ReloadReport) -> Void) {}
        func relaunched() throws -> Relaunch? { try host.relaunched() }
    }

    /// One session that never answers, its process stopped at each `open`
    /// of it, costs itself alone; one whose process another ends (SIGTERM,
    /// as a memory guard sends) is drawn again and costs nothing.
    func testASessionThatNeverAnswersCostsItselfAndAnEndedProcessNothing() throws {
        let out = FileManager.default.temporaryDirectory.appendingPathComponent("tide-mac-host-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: out) }
        let executable = Bundle(for: MacHostTests.self).bundleURL.deletingLastPathComponent().appendingPathComponent("tide-host")
        let host = try MacHost(Builder(package: HostTests.package, product: "TasksScenes"), executable: executable,
                               scratch: out.appendingPathComponent("scratch"), patience: 15)
        defer { host.close() }
        let scenarios = host.catalog.scenarios.map(\.id)
        let (silent, ended) = ("capture-\(scenarios[0])-mac-dark", "capture-\(scenarios[1])-mac-light")
        var toEnd = true
        let meddled = Meddled(host) { command, host in
            guard command.command == .open else { return }
            if command.session == silent { kill(host.pid, SIGSTOP) }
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
        XCTAssertTrue(manifest.crashed[scenarios[0]]?.contains("did not answer within 15 s") == true, said)
        XCTAssertTrue(said.contains("ended by signal 15"), said)
    }
}
