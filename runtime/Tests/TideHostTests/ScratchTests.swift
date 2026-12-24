import Foundation
import XCTest

@testable import TideHost

/// The scratch directory of the real `tide-host serve`, in a temporary
/// directory of the test's own.
final class ScratchTests: XCTestCase {
    /// A host ended by a signal removes its own directory; a host starting
    /// removes one no tide-host's pid names, as SIGKILL leaves, here this
    /// test process's, and no live host's, one under a copy's name
    /// (`HostCopy`) among them.
    func testASignalledServeLeavesNoDirectoryAndAStartRemovesThoseOfEndedHosts() throws {
        let files = FileManager.default
        let temporary = files.temporaryDirectory.appendingPathComponent("tide-scratch-\(UUID().uuidString)")
        defer { try? files.removeItem(at: temporary) }
        let hosts = temporary.appendingPathComponent("tide-hosts-\(getuid())")
        func left() throws -> Set<String> { Set(try files.contentsOfDirectory(atPath: hosts.path)) }

        let copy = try HostCopy()
        defer { copy.remove() }
        let first = try serving(temporary, as: copy.executable)
        let ended = "\(getpid())"
        try files.createDirectory(at: hosts.appendingPathComponent(ended), withIntermediateDirectories: true)
        let second = try serving(temporary)
        let deadline = Date().addingTimeInterval(10)
        while try left().contains(ended), Date() < deadline { usleep(20_000) }
        XCTAssertEqual(try left(), ["\(first.processIdentifier)", "\(second.processIdentifier)"])
        for (host, signal) in [(first, SIGTERM), (second, SIGHUP)] {
            kill(host.processIdentifier, signal)
            host.waitUntilExit()
            XCTAssertEqual(host.terminationStatus, 128 + signal)
        }
        XCTAssertEqual(try left(), [])
    }

    /// `tide-host serve` on the reference prototype, ready, its input open.
    private func serving(_ temporary: URL, as executable: URL? = nil) throws -> Process {
        let process = Process()
        process.executableURL = executable ?? Bundle(for: ScratchTests.self).bundleURL.deletingLastPathComponent().appendingPathComponent("tide-host")
        process.arguments = ["serve", "--package", HostTests.package.path, "--product", "TasksScenes"]
        process.environment = ProcessInfo.processInfo.environment.merging(["TMPDIR": temporary.path]) { $1 }
        let (stdin, stdout) = (Pipe(), Pipe())
        (process.standardInput, process.standardOutput) = (stdin, stdout)
        try process.run()
        addTeardownBlock { if process.isRunning { kill(process.processIdentifier, SIGKILL) } }
        XCTAssertNotNil(Lines(stdout.fileHandleForReading).next(within: 300), "serve said nothing")
        return process
    }
}
