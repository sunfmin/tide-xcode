import Foundation
import XCTest

@testable import TideHost

/// Two hosts started at once on an empty cache build the same package in
/// the same scratch path (ADR 0019's shared runtime): SwiftPM lets one
/// build at a time and has the other wait, saying so on stderr.
final class BuilderTests: XCTestCase {
    /// A package of one dynamic library, in a fresh directory: nothing of it
    /// is built yet.
    static func package() throws -> URL {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("tide-builder-test-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir.appendingPathComponent("Sources/One"), withIntermediateDirectories: true)
        try """
        // swift-tools-version: 5.9
        import PackageDescription
        let package = Package(name: "One", products: [.library(name: "One", type: .dynamic, targets: ["One"])], targets: [.target(name: "One")])
        """.write(to: dir.appendingPathComponent("Package.swift"), atomically: true, encoding: .utf8)
        try "public func one() -> Int { 1 }\n".write(to: dir.appendingPathComponent("Sources/One/One.swift"), atomically: true, encoding: .utf8)
        return dir
    }

    /// The processes that have `file` open.
    static func openers(_ file: URL) -> [pid_t] {
        var pids = [pid_t](repeating: 0, count: 64)
        let size = proc_listpidspath(UInt32(PROC_ALL_PIDS), 0, file.path, 0, &pids, Int32(pids.count * MemoryLayout<pid_t>.size))
        return Array(pids.prefix(max(0, Int(size)) / MemoryLayout<pid_t>.size))
    }

    /// The other host's build holds SwiftPM's lock on the shared scratch
    /// path, as SwiftPM takes it, while this host asks where the products go:
    /// it waits for that build, then answers the directory alone, not
    /// SwiftPM's line about the wait, and builds there.
    func testAHostWaitsForAnotherHostsBuildOfTheSameScratchAndUsesIt() throws {
        let package = try BuilderTests.package()
        defer { try? FileManager.default.removeItem(at: package) }
        let scratch = package.appendingPathComponent(".build/shared").resolvingSymlinksInPath()
        // SwiftPM's lock on a scratch path: a file in $TMPDIR, which
        // `temporaryDirectory` does not follow, named by the path, `/` as
        // `_`, locked with fcntl.
        let temporary = ProcessInfo.processInfo.environment["TMPDIR"].map { URL(fileURLWithPath: $0, isDirectory: true) }
        let lock = (temporary ?? FileManager.default.temporaryDirectory)
            .appendingPathComponent(scratch.path.replacingOccurrences(of: "/", with: "_") + ".lock")
        let fd = open(lock.path, O_RDWR | O_CREAT, 0o644)
        defer { try? FileManager.default.removeItem(at: lock) }
        XCTAssertEqual(lockf(fd, F_TLOCK, 0), 0)

        let builder = Builder(package: package, product: "One", arguments: ["--scratch-path", scratch.path])
        nonisolated(unsafe) var asked: Result<URL, Error>?
        let done = DispatchSemaphore(value: 0)
        DispatchQueue.global().async {
            asked = Result { try builder.binPath() }
            done.signal()
        }
        // Held until SwiftPM is seen waiting on the lock: another process
        // has it open. However slow it is to start, it comes to the lock or
        // ends without it.
        var ended = false
        while !ended, BuilderTests.openers(lock).allSatisfy({ $0 == getpid() }) {
            ended = done.wait(timeout: .now() + .milliseconds(20)) == .success
        }
        XCTAssertFalse(ended, "SwiftPM ended without waiting on \(lock.path)")
        close(fd)
        if !ended { done.wait() }

        let bin = try XCTUnwrap(asked).get()
        XCTAssertTrue(bin.path.hasPrefix(scratch.path + "/"), bin.path)
        XCTAssertEqual(try builder.build().library, bin.appendingPathComponent("libOne.dylib"))
    }
}
