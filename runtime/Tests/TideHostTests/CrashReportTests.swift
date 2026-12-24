#if os(macOS)
import Foundation
import XCTest

@testable import TideHost

/// What the iOS host's error says of an app that crashed, read from the
/// reports macOS writes: here written by the test into a directory of its
/// own, in macOS's `.ips` shape, and found at once.
final class CrashReportTests: XCTestCase {
    var reports: URL!

    override func setUpWithError() throws {
        reports = FileManager.default.temporaryDirectory.appendingPathComponent("tide-crash-reports-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: reports, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: reports)
    }

    /// A report as macOS writes it: a line of header JSON, then the body's.
    @discardableResult
    func write(_ name: String, pid: Int, bundleID: String = "app.tide.host", symbol: String = "TaskDetailScreen.body.getter",
               modified: Date? = nil) throws -> URL {
        let header: [String: Any] = ["bundleID": bundleID]
        let body: [String: Any] = [
            "pid": pid,
            "exception": ["type": "EXC_BREAKPOINT", "signal": "SIGTRAP", "subtype": "at 0x1"],
            "termination": ["indicator": "Trace/BPT trap: 5"],
            "usedImages": [
                ["name": "libswiftCore.dylib", "path": "/usr/lib/swift/libswiftCore.dylib"],
                ["name": "TasksScenes", "path": "/Users/someone/tasks/.build/TasksScenes.framework/TasksScenes"],
            ],
            "faultingThread": 1,
            "threads": [
                ["frames": [["symbol": "mach_msg", "imageIndex": 0]]],
                ["triggered": true, "frames": [
                    ["symbol": "_assertionFailure", "imageIndex": 0],
                    ["symbol": symbol, "imageIndex": 1],
                ]],
            ],
        ]
        let text = String(decoding: try JSONSerialization.data(withJSONObject: header), as: UTF8.self) + "\n"
            + String(decoding: try JSONSerialization.data(withJSONObject: body), as: UTF8.self)
        let url = reports.appendingPathComponent(name)
        try text.write(to: url, atomically: true, encoding: .utf8)
        if let modified { try FileManager.default.setAttributes([.modificationDate: modified], ofItemAtPath: url.path) }
        return url
    }

    /// Whose a crash that came again is, by its first frame that is not the
    /// system's: a simulator's system is on a volume of its own.
    func testTheFirstFrameThatIsNotTheSystemsSaysWhoseTheCrashIs() throws {
        func report(_ frames: [(String, String)], in simulator: Bool = false) throws -> CrashReport {
            let images = frames.map { ["name": URL(fileURLWithPath: $0.1).lastPathComponent, "path": $0.1] } + (simulator ? [["name": "dyld_sim", "path": "/Volumes/VOLUME/*/dyld_sim"]] : [])
            let body: [String: Any] = ["pid": 1, "usedImages": images, "faultingThread": 0,
                                       "threads": [["frames": frames.enumerated().map { ["symbol": $1.0, "imageIndex": $0] }]]]
            let text = "{}\n" + String(decoding: try JSONSerialization.data(withJSONObject: body), as: UTF8.self)
            return try XCTUnwrap(CrashReport.parse(text, path: "/r.ips")).report
        }
        let swiftUI = ("SizeFittingState.applyChildren", "/Volumes/VOLUME/*/SwiftUI.framework/SwiftUI")
        let app = ("Table.body.getter", "/Users/USER/TideHost.app/KueinScenes"), host = ("Canvas.draw", "/Users/USER/TideHost.app/tide-ios-host")
        let own = try report([swiftUI, app, host], in: true)
        XCTAssertEqual(own.own, ["Table.body.getter (KueinScenes)", "Canvas.draw (tide-ios-host)"])
        XCTAssertEqual(own.blame, "the crash is the app's, at `Table.body.getter (KueinScenes)`, the first frame that is not the system's")
        // On a Mac, an app built on another volume is there too.
        XCTAssertEqual(try report([("Table.body.getter", "/Volumes/VOLUME/*/KueinScenes")]).own, ["Table.body.getter (KueinScenes)"])
        // A view the system lays out leaves no frame of the app's: the trial's crash.
        let laidOut = try report(Array(repeating: swiftUI, count: 7) + [host], in: true).blame
        XCTAssertTrue(laidOut.hasPrefix("the crash is the app's, in a view the system was drawing") && laidOut.contains("`Canvas.draw (tide-ios-host)`"), laidOut)
        let copy = ("Canvas.draw", "/Users/USER/TideHost.app/tide-ios-host.a1b2c3")
        XCTAssertTrue(try report([swiftUI, copy], in: true).blame.hasPrefix("the crash is tide-xcode's own"), "a copy under a name of its own is the host too")
        XCTAssertTrue(try report([swiftUI, host], in: true).blame.hasPrefix("the crash is tide-xcode's own, at `Canvas.draw"))
        XCTAssertEqual(try report([swiftUI], in: true).blame, "the crash is the app's, every frame of the crashed thread the system's")
    }

    func newest(pid: Int32?, bundleID: String? = nil, since: Date) -> CrashReport? {
        CrashReport.newest(of: "tide-ios-host", pid: pid, bundleID: bundleID, since: since, in: reports, patience: 0)
    }

    /// The report of the pid asked, written since the launch: its exception,
    /// the system's reason, its crashed thread's frames, the app's own apart.
    func testTheReportOfTheProcessNamesItsExceptionReasonAndOwnFrames() throws {
        let launched = Date()
        let path = try write("tide-ios-host-2026-12-14-070000.ips", pid: 42)
        try write("tide-ios-host-2026-12-14-070001.ips", pid: 43, symbol: "OtherScreen.body.getter")
        let report = try XCTUnwrap(newest(pid: 42, since: launched))
        XCTAssertEqual(report.exception, "EXC_BREAKPOINT (SIGTRAP) at 0x1")
        XCTAssertEqual(report.termination, "Trace/BPT trap: 5")
        XCTAssertEqual(report.frames, ["_assertionFailure (libswiftCore.dylib)", "TaskDetailScreen.body.getter (TasksScenes)"])
        XCTAssertEqual(report.own, ["TaskDetailScreen.body.getter (TasksScenes)"])
        let found = try XCTUnwrap(report.path)
        XCTAssertEqual(URL(fileURLWithPath: found).lastPathComponent, path.lastPathComponent)
        XCTAssertEqual(report.summary, "EXC_BREAKPOINT (SIGTRAP) at 0x1; Trace/BPT trap: 5; "
            + "crashed thread: _assertionFailure (libswiftCore.dylib) < TaskDetailScreen.body.getter (TasksScenes); "
            + "its first own frames: TaskDetailScreen.body.getter (TasksScenes); report: \(found)")
    }

    /// An app that ends while asked is not waited for: its pipe, held open
    /// here, does not end with it, and what it said before is taken first.
    @MainActor
    func testAnAppThatEndedIsNotWaitedFor() throws {
        let pipe = Pipe()
        let lines = Lines(pipe.fileHandleForReading)
        pipe.fileHandleForWriting.write(Data("devicectl\n{}\n".utf8))
        var skipped: [String] = []
        XCTAssertEqual(Launched.next(lines, skipped: &skipped, while: { false }), "{}")
        let asked = Date()
        XCTAssertNil(Launched.next(lines, skipped: &skipped, while: { Date().timeIntervalSince(asked) < 0.5 }))
        XCTAssertLessThan(Date().timeIntervalSince(asked), 10)
        XCTAssertEqual(skipped, ["devicectl"])
    }

    /// Without a pid, the newest report of the bundle; another process's
    /// reports, ones from before the launch and text that is no report are
    /// never it, and with none left there is none.
    func testOnlyAReportOfTheProcessAndItsBundleSinceTheLaunchIsFound() throws {
        let launched = Date()
        try write("tide-ios-host-old.ips", pid: 7, modified: launched.addingTimeInterval(-60))
        try write("other-app-2026.ips", pid: 7)
        try "not a report".write(to: reports.appendingPathComponent("tide-ios-host-garbled.ips"), atomically: true, encoding: .utf8)
        XCTAssertNil(newest(pid: 7, since: launched))
        XCTAssertNil(newest(pid: nil, bundleID: "app.tide.host", since: launched))

        try write("tide-ios-host-another-bundle.ips", pid: 8, bundleID: "app.other")
        XCTAssertNil(newest(pid: nil, bundleID: "app.tide.host", since: launched))
        let ours = try write("tide-ios-host-ours.ips", pid: 9)
        XCTAssertEqual(newest(pid: nil, bundleID: "app.tide.host", since: launched).flatMap(\.path).map { URL(fileURLWithPath: $0).lastPathComponent }, ours.lastPathComponent)
    }

    /// With no report of a crash, the error says macOS stops at 25 of one
    /// process name once the directory holds them, those of other names
    /// (a copy's, `HostCopy`) uncounted.
    func testACrashWithNoReportSaysMacOSStopsAt25OfOneNameOnceItHoldsThem() throws {
        for n in 1...24 { try write("tide-ios-host-\(n).ips", pid: n) }
        for n in 1...3 { try write("tide-ios-host.a1b2c3-\(n).ips", pid: n) }
        XCTAssertEqual(CrashReport.missing(of: "tide-ios-host", in: reports), "macOS wrote no crash report of it within 40 s")
        try write("tide-ios-host-25.ips", pid: 25)
        let said = CrashReport.missing(of: "tide-ios-host", in: reports)
        XCTAssertTrue(said.hasPrefix("macOS wrote no crash report of it within 40 s: it stops at 25 for one process name, and \(reports.path) holds 25 of `tide-ios-host`"), said)
    }
}
#endif
