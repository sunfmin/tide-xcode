import Foundation

/// A prototype's scenarios as data: generated from the Swift declarations,
/// never written by hand. It is what `tide-host export` prints and what a
/// remote client or replay reads (ADR 0002, "Generate any interchange
/// representation from Swift").
public struct Catalog: Codable, Equatable {
    /// The version of the module boundary this catalog came through: 2
    /// since a library answers what its views sent (`sent`).
    public static let abi = 2

    /// The module ABIs a host built with this TideScene reads: a library
    /// of another is refused with a typed fault, `module_abi`, naming both
    /// (docs/adr/0007-native-host.md). Each one has its golden fixtures
    /// under `fixtures/module/abi-<n>/`, which the tests hold the types to.
    public static let readable: ClosedRange<Int> = 2...2

    public var abi: Int
    public var prototype: String
    public var screens: [String]
    public var variants: [Variant]
    public var scenarios: [Entry]

    public struct Entry: Codable, Equatable {
        public var id: String
        public var title: String
        /// The screen the scenario starts on, and the one it ends on.
        public var screen: String
        public var ends: String
        /// The steps, each encoded from its typed action.
        public var steps: [JSONValue]
        public var expect: [Expectation]
        /// What the expectations found, empty when every one holds.
        public var failures: [String]
        /// The item its finished frame is scrolled to; none in the top's.
        public var scroll: String?
    }
}

extension Catalog {
    public init<P: Prototype>(_ prototype: P.Type) {
        let encoder = JSONEncoder()
        let entries = P.scenarios.map { scenario in
            Entry(
                id: scenario.id,
                title: scenario.title,
                screen: P.screen(of: scenario.state),
                ends: P.screen(of: scenario.shown),
                steps: scenario.steps.map { step in
                    (try? JSONValue(encoding: step, with: encoder)) ?? .null
                },
                expect: scenario.expect,
                failures: scenario.failures(),
                scroll: scenario.scroll
            )
        }
        var screens: [String] = []
        for entry in entries where !screens.contains(entry.screen) { screens.append(entry.screen) }
        self.init(abi: Catalog.abi, prototype: P.name, screens: screens, variants: P.variants, scenarios: entries)
    }
}

extension Prototype {
    /// The variants this prototype is captured in.
    public static var variants: [Variant] { Variant.standard }
}

/// Any JSON value, carried through without a type of its own.
public enum JSONValue: Codable, Equatable, Sendable {
    case null
    case bool(Bool)
    case number(Double)
    case string(String)
    case array([JSONValue])
    case object([String: JSONValue])

    public init<T: Encodable>(encoding value: T, with encoder: JSONEncoder = JSONEncoder()) throws {
        self = try JSONDecoder().decode(JSONValue.self, from: encoder.encode(value))
    }

    /// This value decoded as `type`.
    public func decode<T: Decodable>(_ type: T.Type) throws -> T {
        try JSONDecoder().decode(type, from: JSONEncoder().encode(self))
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if container.decodeNil() {
            self = .null
        } else if let value = try? container.decode(Bool.self) {
            self = .bool(value)
        } else if let value = try? container.decode(Double.self) {
            self = .number(value)
        } else if let value = try? container.decode(String.self) {
            self = .string(value)
        } else if let value = try? container.decode([JSONValue].self) {
            self = .array(value)
        } else {
            self = .object(try container.decode([String: JSONValue].self))
        }
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        switch self {
        case .null: try container.encodeNil()
        case .bool(let value): try container.encode(value)
        case .number(let value): try container.encode(value)
        case .string(let value): try container.encode(value)
        case .array(let value): try container.encode(value)
        case .object(let value): try container.encode(value)
        }
    }
}
