import Foundation
import XCTest

@testable import TideHost

/// Which host owns each identifier of the iOS host's app: a free one is
/// taken first, one whose owner is gone only when none is free, ending its
/// app, and a refusal names each live owner. The processes and apps are
/// stand-ins: `apps` runs under identifiers, `live` are pids that run.
final class ClaimsTests: XCTestCase {
    var directory: URL!
    var apps: [String: Int32] = [:]
    var live: Set<Int32> = []
    var ended: [Int32] = []

    override func setUp() {
        directory = FileManager.default.temporaryDirectory.appendingPathComponent("tide-claims-\(UUID().uuidString)")
    }

    override func tearDown() { try? FileManager.default.removeItem(at: directory) }

    func claims(_ me: Int32) -> Claims {
        var claims = Claims(directory: directory)
        claims.me = me
        claims.alive = { [unowned self] in live.contains($0) }
        claims.app = { [unowned self] in apps[$0] }
        claims.end = { [unowned self] pid, bundleID in
            ended.append(pid)
            apps[bundleID] = nil
        }
        return claims
    }

    func testAFreeIdentifierIsTakenBeforeAStaleOneAndALiveOwnersNever() {
        live = [100]
        let first = claims(100)
        XCTAssertEqual(first.take(["a", "b", "c"]), .taken("a", ended: nil, owner: nil))
        apps["a"] = 1
        // b runs an app no one claimed: a tide-host older than claims, or one killed.
        apps["b"] = 2
        live.insert(200)
        XCTAssertEqual(claims(200).take(["a", "b", "c"]), .taken("c", ended: nil, owner: nil), "a is 100's; b is not ended while c is free")
        XCTAssertEqual(ended, [])
    }

    /// One process claims at a time: a claim waits while another holds the
    /// directory's lock, and takes its identifier once it is let go.
    func testAClaimWaitsWhileAnotherHoldsTheDirectorysLock() throws {
        live = [100]
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let lock = open(directory.appendingPathComponent("lock").path, O_CREAT | O_RDWR, 0o600)
        XCTAssertGreaterThanOrEqual(lock, 0)
        XCTAssertEqual(flock(lock, LOCK_EX), 0)
        let claims = claims(100)
        nonisolated(unsafe) var taken: Claims.Taken?
        let done = DispatchSemaphore(value: 0)
        DispatchQueue.global().async {
            taken = claims.take(["a"])
            done.signal()
        }
        XCTAssertEqual(done.wait(timeout: .now() + 0.5), .timedOut, "claimed while the lock was held")
        close(lock)
        XCTAssertEqual(done.wait(timeout: .now() + 10), .success)
        XCTAssertEqual(taken, .taken("a", ended: nil, owner: nil))
    }

    func testAnIdentifierWhoseOwnerIsGoneIsTakenBackEndingItsApp() {
        live = [100]
        let gone = claims(100)
        XCTAssertEqual(gone.take(["a", "b"]), .taken("a", ended: nil, owner: nil))
        gone.launched("a", app: 7)
        apps["a"] = 7
        apps["b"] = 8
        live = [200]
        XCTAssertEqual(claims(200).take(["a", "b"]), .taken("a", ended: 7, owner: 100))
        XCTAssertEqual(ended, [7])
    }

    func testEveryIdentifierHeldByALiveOwnerIsRefusedNamingEach() {
        live = [100, 200, 300]
        XCTAssertEqual(claims(100).take(["a", "b"]), .taken("a", ended: nil, owner: nil))
        XCTAssertEqual(claims(200).take(["a", "b"]), .taken("b", ended: nil, owner: nil))
        (apps["a"], apps["b"]) = (1, 2)
        let third = claims(300)
        guard case .held(let owners) = third.take(["a", "b"]) else { return XCTFail("taken") }
        XCTAssertEqual(owners, ["a": 100, "b": 200])
        XCTAssertEqual(third.owners(owners), "a by tide-host pid 100, b by tide-host pid 200")
        XCTAssertEqual(ended, [])
    }

    /// People's hosts and workers' hosts draw from pools of their own: one
    /// held whole leaves every identifier of the other free, and its
    /// refusal names it and its holders.
    func testAPoolHeldWholeRefusesItsOwnAndLeavesTheOtherFree() throws {
        for (full, other, first) in [(Pool.host, Pool.live, "dev.tidexcode.live.1"), (.live, .host, "dev.tidexcode.host")] {
            live = [100, 200]
            let holder = claims(100)
            for (n, bundleID) in full.bundleIDs.enumerated() {
                XCTAssertEqual(holder.take(full.bundleIDs), .taken(bundleID, ended: nil, owner: nil))
                apps[bundleID] = Int32(n + 1)
            }
            guard case .held(let owners) = claims(200).take(full.bundleIDs) else { return XCTFail("taken") }
            let said = full.refusal(claims(200).owners(owners))
            XCTAssertTrue(said.contains("the \(full.rawValue) pool") && said.contains("\(full.bundleIDs[0]) by tide-host pid 100"), said)
            XCTAssertEqual(claims(200).take(other.bundleIDs), .taken(first, ended: nil, owner: nil))
            XCTAssertEqual(ended, [], "no app of either ended")
            try FileManager.default.removeItem(at: directory)
            apps = [:]
        }
        XCTAssertTrue(Set(Pool.host.bundleIDs).isDisjoint(with: Pool.live.bundleIDs))
    }

    /// Two hosts in one process: the app of the first holds its identifier
    /// from the second, which is never taken for stale.
    func testAnotherHostOfThisProcessKeepsItsIdentifier() {
        live = [100]
        let mine = claims(100)
        XCTAssertEqual(mine.take(["a", "b"]), .taken("a", ended: nil, owner: nil))
        apps["a"] = 1
        XCTAssertEqual(mine.take(["a", "b"]), .taken("b", ended: nil, owner: nil))
        apps["b"] = 2
        XCTAssertEqual(mine.take(["a", "b"]), .held(["a": 100, "b": 100]))
        XCTAssertEqual(mine.owners(["a": 100]), "a by this process")
    }

    func testReleasedOrEndedOnExitAnIdentifierIsFreeAgain() {
        live = [100, 200]
        let mine = claims(100)
        XCTAssertEqual(mine.take(["a"]), .taken("a", ended: nil, owner: nil))
        claims(200).release("a")
        XCTAssertEqual(claims(200).take(["a"]), .held(["a": 100]), "only its owner gives it up")
        mine.release("a")
        XCTAssertEqual(claims(200).take(["a"]), .taken("a", ended: nil, owner: nil))
    }

    /// A signal ends a host between its launch and the launch's record: its
    /// exit gives the identifier up while its main thread goes on, and the
    /// record it then makes never takes the identifier from the host that
    /// took it since.
    func testALaunchRecordedAfterItsIdentifierWasGivenUpLeavesItToItsNewOwner() {
        live = [100, 200]
        XCTAssertEqual(claims(100).take(["a"]), .taken("a", ended: nil, owner: nil))
        claims(100).endAll()
        XCTAssertEqual(claims(200).take(["a"]), .taken("a", ended: nil, owner: nil))
        claims(100).launched("a", app: 7)
        XCTAssertEqual(claims(300).take(["a"]), .held(["a": 200]))
        XCTAssertEqual(claims(100).all()["a"], Claims.Claim(owner: 200))
    }

    func testEndingAllEndsOnlyThisProcesssAppsAndGivesUpTheirIdentifiers() {
        let mine = Process()
        mine.executableURL = URL(fileURLWithPath: "/bin/sleep")
        mine.arguments = ["30"]
        XCTAssertNoThrow(try mine.run())
        live = [100, 200]
        XCTAssertEqual(claims(100).take(["a", "b"]), .taken("a", ended: nil, owner: nil))
        claims(100).launched("a", app: mine.processIdentifier)
        XCTAssertEqual(claims(200).take(["a", "b"]), .taken("b", ended: nil, owner: nil))
        claims(100).endAll()
        mine.waitUntilExit()
        XCTAssertEqual(mine.terminationReason, .uncaughtSignal)
        XCTAssertEqual(claims(200).take(["a"]), .taken("a", ended: nil, owner: nil), "a given up")
        XCTAssertEqual(claims(300).take(["b"]), .held(["b": 200]), "b still 200's")
    }

    /// `ioreg -n Root -d1 -a` as a Mac answers it.
    func ioreg(_ sessions: [[String: Any]]) throws -> Data {
        try PropertyListSerialization.data(fromPropertyList: ["IOConsoleUsers": sessions], format: .xml, options: 0)
    }

    func testNoSessionOnTheConsoleIsRefusedNamingTheFixAndALockedOneIsNot() throws {
        let session: [String: Any] = ["kCGSSessionUserIDKey": 502, "kCGSSessionOnConsoleKey": true, "CGSSessionScreenIsLocked": false]
        XCTAssertNil(Console.refusal(try ioreg([session]), user: 502))
        var locked = session
        locked["CGSSessionScreenIsLocked"] = true
        XCTAssertNil(Console.refusal(try ioreg([locked]), user: 502), "locked, the app still gets its scene")
        let said = try XCTUnwrap(Console.refusal(try ioreg([session]), user: 501))
        XCTAssertTrue(said.hasPrefix("this user has no session on this Mac's console"), said)
        XCTAssertTrue(said.contains("log in at the console as this user"), said)
        var away = session
        away["kCGSSessionOnConsoleKey"] = false
        XCTAssertNotNil(Console.refusal(try ioreg([away]), user: 502), "switched away from")
        XCTAssertNotNil(Console.refusal(try ioreg([]), user: 502), "no one logged in")
    }
}
