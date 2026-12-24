import Foundation
import XCTest

@testable import TideHost

/// The built `tide-host` under a name of its own, `tide-host.<tag>`, beside
/// it, where its libraries resolve.
struct HostCopy {
    /// Its name is 16 characters: `proc_name` cuts one at 32.
    let executable: URL

    init() throws {
        let host = Bundle(for: HostTests.self).bundleURL.deletingLastPathComponent().appendingPathComponent("tide-host")
        executable = host.deletingLastPathComponent().appendingPathComponent("tide-host.\(UUID().uuidString.prefix(6).lowercased())")
        try FileManager.default.copyItem(at: host, to: executable)
    }

    func remove() { try? FileManager.default.removeItem(at: executable) }
}

extension CrashReport {
    /// Removes macOS's crash reports of the process name `process` alone.
    static func remove(of process: String) {
        for report in held(of: process, in: directory) { try? FileManager.default.removeItem(at: report) }
    }
}
