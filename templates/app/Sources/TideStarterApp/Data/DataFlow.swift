import Foundation
import SwiftUI
import TideScene

/// The storage's fixtures: the files it holds, whether it takes writes,
/// and how many opens fail in a migration step before one succeeds.
public struct DataFixtures: Codable, Equatable, Sendable {
    public var file: String?
    public var backup: String?
    public var writable: Bool
    public var failingOpens: Int

    public init(file: String?, backup: String? = nil, writable: Bool = true, failingOpens: Int = 0) {
        self.file = file
        self.backup = backup
        self.writable = writable
        self.failingOpens = failingOpens
    }

    /// A document of each older version, as that version's app wrote it.
    public static let version1 = #"{"version":1,"entries":[{"id":"e1","title":"Plan the first screen","done":false},{"id":"e2","title":"Review it","done":true}]}"#
    public static let version2 = #"{"version":2,"entries":[{"id":"e1","title":"Plan the first screen","done":false,"created":1767258000}]}"#

    /// Version 1 data migrates to the current version.
    public static let success = DataFixtures(file: version1)
    /// The last migration was interrupted: a half-written file, and the
    /// backup it was made from.
    public static let cancellation = DataFixtures(file: #"{"version":2,"entr"#, backup: version1)
    /// The storage refuses writes.
    public static let denial = DataFixtures(file: version2, writable: false)
    /// A migration step fails once; the retry succeeds.
    public static let recovery = DataFixtures(file: version1, failingOpens: 1)

    public static func of(_ fixture: FixtureCase) -> DataFixtures {
        switch fixture {
        case .success: return success
        case .cancellation: return cancellation
        case .denial: return denial
        case .recovery: return recovery
        }
    }

    /// Opens the store on these files, then keeps what it left on them.
    mutating func open() -> DataFlow.Opened {
        let storage = MemoryStorage(
            files: [DataStore.file: file, DataStore.backup: backup].compactMapValues { $0.map { Data($0.utf8) } },
            writable: writable
        )
        var migrations = Schema.migrations
        if failingOpens > 0 {
            failingOpens -= 1
            migrations.insert(Schema.Migration(from: 1) { _ in throw DataError.migrationFailed(from: 1, reason: "the disk is full") }, at: 0)
        }
        defer {
            file = storage.files[DataStore.file].map { String(decoding: $0, as: UTF8.self) }
            backup = storage.files[DataStore.backup].map { String(decoding: $0, as: UTF8.self) }
        }
        do {
            switch try DataStore(storage: storage, migrations: migrations).open() {
            case .opened(let data, let from): return .ready(entries: data.entries.count, migratedFrom: from)
            case .readOnly(let data): return .readOnly(entries: data.entries.count)
            case .recovered(let from, _): return .recovered(from: from)
            }
        } catch {
            return .refused("\(error)")
        }
    }
}

/// Opening the app's data: migrated when older, read-only when the storage
/// refuses writes, put back and retried when a migration fails.
public enum DataFlow: Prototype {
    public enum Opened: Codable, Equatable {
        case ready(entries: Int, migratedFrom: Int?)
        case readOnly(entries: Int)
        case recovered(from: Int)
        case refused(String)
    }

    public struct State: Codable, Equatable {
        public var opened: Opened?
        public init(opened: Opened? = nil) { self.opened = opened }
    }

    public enum Action: Codable, Equatable {
        case open
    }

    public static let name = "Data"

    public static func screen(of state: State) -> String { "data" }

    public static func reduce(_ state: inout State, _ action: Action, _ world: inout World<Action, DataFixtures>) {
        switch action {
        case .open: state.opened = world.fixtures.open()
        }
    }

    public static func semantics(of state: State) -> [SemanticItem] {
        var shown = [SemanticItem(DataID.title, role: "title", label: "Your Data")]
        switch state.opened {
        case nil:
            shown.append(SemanticItem(DataID.open, role: "button", label: "Open"))
        case .ready(let entries, let from)?:
            shown.append(SemanticItem(DataID.ready, role: "banner", label: "\(entries) entries"))
            if let from { shown.append(SemanticItem(DataID.migrated, role: "banner", label: "Updated from version \(from)")) }
        case .readOnly(let entries)?:
            shown.append(SemanticItem(DataID.readOnly, role: "banner", label: "\(entries) entries, read-only: changes cannot be saved."))
        case .recovered?:
            shown.append(SemanticItem(DataID.recovered, role: "banner", label: "Your data could not be updated and was kept as it was."))
            shown.append(SemanticItem(DataID.retry, role: "button", label: "Try Again"))
        case .refused(let reason)?:
            shown.append(SemanticItem(DataID.refused, role: "banner", label: reason))
        }
        return shown
    }

    @MainActor
    public static func view(_ state: State, send: @escaping (Action) -> Void) -> some View {
        CapabilityScreen(semantics(of: state)) { id in
            if id == DataID.open || id == DataID.retry { send(.open) }
        }
    }

    public static let scenarios: [Scenario<DataFlow>] = [
        Scenario(
            "data-success", "Version 1 data migrates to the current version", state: State(), fixtures: .success,
            steps: [.send(.open)],
            expect: [.shows(DataID.ready), .shows(DataID.migrated)]
        ),
        Scenario(
            "data-cancellation", "An interrupted migration resumes from its backup", state: State(), fixtures: .cancellation,
            steps: [.send(.open)],
            expect: [.shows(DataID.ready), .shows(DataID.migrated), .hides(DataID.refused)]
        ),
        Scenario(
            "data-denial", "Storage refuses writes: read-only", state: State(), fixtures: .denial,
            steps: [.send(.open)],
            expect: [.shows(DataID.readOnly)]
        ),
        Scenario(
            "data-recovery", "A failed migration keeps the data, and the retry migrates", state: State(), fixtures: .recovery,
            steps: [.send(.open), .send(.open)],
            expect: [.shows(DataID.ready), .hides(DataID.recovered)]
        ),
    ]
}

/// The data screen's semantic IDs.
public enum DataID {
    public static let title = "data.title"
    public static let open = "data.open"
    public static let ready = "data.ready"
    public static let migrated = "data.migrated"
    public static let readOnly = "data.read-only"
    public static let recovered = "data.recovered"
    public static let retry = "data.retry"
    public static let refused = "data.refused"
}
