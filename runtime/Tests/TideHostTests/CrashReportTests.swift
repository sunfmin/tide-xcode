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
        XCTAssertEqual(URL(fileURLWithPath: report.path).lastPathComponent, path.lastPathComponent)
        XCTAssertEqual(report.summary, "EXC_BREAKPOINT (SIGTRAP) at 0x1; Trace/BPT trap: 5; "
            + "crashed thread: _assertionFailure (libswiftCore.dylib) < TaskDetailScreen.body.getter (TasksScenes); "
            + "its first own frames: TaskDetailScreen.body.getter (TasksScenes); report: \(report.path)")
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
        XCTAssertEqual(newest(pid: nil, bundleID: "app.tide.host", since: launched).map { URL(fileURLWithPath: $0.path).lastPathComponent }, ours.lastPathComponent)
    }
}
#endif
