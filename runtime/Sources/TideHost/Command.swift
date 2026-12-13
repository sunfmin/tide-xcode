import Foundation

/// The one place the host starts another program. It refuses anything that
/// would boot or drive a simulator (ADR 0002: none in development or in
/// automated checks), and keeps every command line it ran, so a test can
/// show none did.
public enum Command {
    nonisolated(unsafe) public private(set) static var ran: [[String]] = []
    private static let lock = NSLock()

    /// What a command line must not contain: each starts or targets a
    /// simulator.
    public static let forbidden = ["simctl", "iphonesimulator", "Simulator", "xrsimulator", "watchsimulator", "appletvsimulator"]

    public struct Result {
        public var status: Int32
        public var output: String
        public var seconds: Double
    }

    /// Runs `arguments` (the program first, looked up on PATH), its stdout
    /// and stderr together.
    @discardableResult
    public static func run(_ arguments: [String], in directory: URL? = nil, environment: [String: String]? = nil) throws -> Result {
        if let word = arguments.first(where: { argument in forbidden.contains { argument.contains($0) } }) {
            throw HostError.refused("`\(arguments.joined(separator: " "))` would use a simulator (\(word)); the host runs on macOS alone (ADR 0002)")
        }
        lock.withLock { ran.append(arguments) }
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/env")
        process.arguments = arguments
        process.currentDirectoryURL = directory
        if let environment { process.environment = environment }
        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = pipe
        let start = Monotonic.now()
        try process.run()
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        return Result(status: process.terminationStatus, output: String(decoding: data, as: UTF8.self), seconds: Monotonic.since(start) / 1000)
    }
}

/// The monotonic clock every measurement reads (ADR 0002).
public enum Monotonic {
    public static func now() -> UInt64 { DispatchTime.now().uptimeNanoseconds }

    /// Milliseconds since `start`.
    public static func since(_ start: UInt64) -> Double {
        Double(now() - start) / 1_000_000
    }
}
