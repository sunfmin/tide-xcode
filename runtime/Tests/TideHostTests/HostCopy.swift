import Foundation
import XCTest

@testable import TideHost

/// The built `tide-host` under a name no run had before, beside it, where
/// its libraries resolve: macOS writes 25 crash reports of one process name
/// and then none.
struct HostCopy {
    /// Its name is 16 characters: `proc_name` cuts one at 32.
    let executable: URL

    init() throws {
        let host = Bundle(for: HostTests.self).bundleURL.deletingLastPathComponent().appendingPathComponent("tide-host")
        executable = host.deletingLastPathComponent().appendingPathComponent("tide-host.\(UUID().uuidString.prefix(6).lowercased())")
        try FileManager.default.copyItem(at: host, to: executable)
    }

    /// Removes it, and macOS's crash reports of its name alone.
    func remove() {
        let (files, reports) = (FileManager.default, CrashReport.directory)
        try? files.removeItem(at: executable)
        for name in (try? files.contentsOfDirectory(atPath: reports.path)) ?? [] where name.hasPrefix(executable.lastPathComponent + "-") {
            try? files.removeItem(at: reports.appendingPathComponent(name))
        }
    }
}
