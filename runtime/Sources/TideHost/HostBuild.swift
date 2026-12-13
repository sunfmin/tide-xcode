import Foundation

/// The host that made a record: the tide-xcode that built it and the digest
/// of the runtime it built it from (docs/adr/0019-host-in-tide-xcode.md).
/// tide-xcode passes it as `--host-build`; never `runtime`, which names the
/// target's runtime.
public struct HostBuild: Codable, Equatable, Sendable {
    public var tool: String
    public var digest: String

    public init(tool: String, digest: String) {
        self.tool = tool
        self.digest = digest
    }
}

/// `record` with the host that made it, `host_build`, beside its own
/// fields; as `record` alone when no host build is known.
public struct Stamped<Record: Encodable>: Encodable {
    public var record: Record
    public var hostBuild: HostBuild?

    public init(_ record: Record, by hostBuild: HostBuild?) {
        self.record = record
        self.hostBuild = hostBuild
    }

    enum Key: String, CodingKey { case hostBuild = "host_build" }

    public func encode(to encoder: Encoder) throws {
        try record.encode(to: encoder)
        var container = encoder.container(keyedBy: Key.self)
        try container.encodeIfPresent(hostBuild, forKey: .hostBuild)
    }
}
