import Foundation

/// The app's stored data at its current schema version. Each older version
/// is read once, migrated step by step, and never written again.
public struct StoredData: Codable, Equatable, Sendable {
    /// Bump with each new step in `Schema.migrations`.
    public static let version = 3

    public struct Entry: Codable, Equatable, Sendable {
        public var id: String
        public var title: String
        public var done: Bool
        /// Added in version 2.
        public var created: Date
        /// Added in version 3: the list the entry belongs to.
        public var list: String

        public init(id: String, title: String, done: Bool, created: Date, list: String) {
            self.id = id
            self.title = title
            self.done = done
            self.created = created
            self.list = list
        }
    }

    public var version: Int
    public var entries: [Entry]

    public init(entries: [Entry]) {
        self.version = Self.version
        self.entries = entries
    }
}

/// The schema's history: each step migrates the document of its version to
/// the next, as JSON, so an old document needs no old Swift type.
public enum Schema {
    public typealias Document = [String: Any]

    /// One step: the version it reads, and how it writes the next.
    public struct Migration: Sendable {
        public var from: Int
        public var migrate: @Sendable (Document) throws -> Document

        public init(from: Int, migrate: @escaping @Sendable (Document) throws -> Document) {
            self.from = from
            self.migrate = migrate
        }
    }

    /// Version 1 → 2: each entry gets the date it was created, the epoch
    /// of the store when the old one kept none. Version 2 → 3: each entry
    /// joins the list `inbox`.
    public static let migrations: [Migration] = [
        Migration(from: 1) { doc in
            var doc = doc
            doc["entries"] = try entries(doc).map { entry in
                var entry = entry
                entry["created"] = entry["created"] ?? 0
                return entry
            }
            return doc
        },
        Migration(from: 2) { doc in
            var doc = doc
            doc["entries"] = try entries(doc).map { entry in
                var entry = entry
                entry["list"] = "inbox"
                return entry
            }
            return doc
        },
    ]

    static func entries(_ doc: Document) throws -> [Document] {
        guard let entries = doc["entries"] as? [Document] else { throw DataError.unreadable("no entries") }
        return entries
    }
}

/// Why the data could not be opened as it should.
public enum DataError: Error, Equatable {
    case unreadable(String)
    /// A newer app wrote it: this one does not write over it.
    case newerVersion(Int)
    case migrationFailed(from: Int, reason: String)
    case notWritable
}

/// Where the bytes live: the module's replaceable dependency.
public protocol DataStorage: AnyObject {
    func read(_ name: String) throws -> Data?
    func write(_ name: String, _ data: Data) throws
    func remove(_ name: String) throws
}

/// The live storage: files in the app's Application Support directory.
public final class FileStorage: DataStorage {
    let directory: URL

    public init(directory: URL) { self.directory = directory }

    public static func applicationSupport() throws -> FileStorage {
        let url = try FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
        return FileStorage(directory: url.appendingPathComponent("Data", isDirectory: true))
    }

    public func read(_ name: String) throws -> Data? {
        let url = directory.appendingPathComponent(name)
        return FileManager.default.fileExists(atPath: url.path) ? try Data(contentsOf: url) : nil
    }

    public func write(_ name: String, _ data: Data) throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try data.write(to: directory.appendingPathComponent(name), options: .atomic)
    }

    public func remove(_ name: String) throws {
        let url = directory.appendingPathComponent(name)
        if FileManager.default.fileExists(atPath: url.path) { try FileManager.default.removeItem(at: url) }
    }
}

/// Storage in memory, on fixtures: what it holds, and whether it refuses
/// writes.
public final class MemoryStorage: DataStorage {
    public private(set) var files: [String: Data]
    let writable: Bool

    public init(files: [String: Data] = [:], writable: Bool = true) {
        self.files = files
        self.writable = writable
    }

    public func read(_ name: String) throws -> Data? { files[name] }

    public func write(_ name: String, _ data: Data) throws {
        guard writable else { throw DataError.notWritable }
        files[name] = data
    }

    public func remove(_ name: String) throws {
        guard writable else { throw DataError.notWritable }
        files[name] = nil
    }
}

/// What opening the store answers.
public enum OpenOutcome: Equatable {
    /// Opened at the current version, migrated from `from` when older.
    case opened(StoredData, migratedFrom: Int?)
    /// A migration failed: the data was put back as it was, untouched, and
    /// the app runs read-only on what it could read until a retry succeeds.
    case recovered(from: Int, reason: String)
    /// The storage refuses writes: the data is read, migrated in memory, and
    /// nothing is written.
    case readOnly(StoredData)
}

/// The store: opens the data, migrating an older version with a backup
/// first, and puts the backup back when a step fails.
public struct DataStore {
    public static let file = "data.json"
    public static let backup = "data.backup.json"

    let storage: DataStorage
    let migrations: [Schema.Migration]

    public init(storage: DataStorage, migrations: [Schema.Migration] = Schema.migrations) {
        self.storage = storage
        self.migrations = migrations
    }

    public func open() throws -> OpenOutcome {
        // A backup left behind means the last migration never finished (the
        // app quit or crashed in it): the backup is the data as it was.
        if let interrupted = try storage.read(Self.backup) {
            try? storage.write(Self.file, interrupted)
        }
        guard let bytes = try storage.read(Self.file) else {
            let empty = StoredData(entries: [])
            do { try save(empty) } catch DataError.notWritable { return .readOnly(empty) }
            return .opened(empty, migratedFrom: nil)
        }
        guard var doc = try JSONSerialization.jsonObject(with: bytes) as? Schema.Document,
              let version = doc["version"] as? Int else {
            throw DataError.unreadable("\(Self.file) is not a versioned document")
        }
        if version > StoredData.version { throw DataError.newerVersion(version) }
        if version == StoredData.version { return .opened(try decode(doc), migratedFrom: nil) }
        do {
            for step in migrations.filter({ $0.from >= version }).sorted(by: { $0.from < $1.from }) {
                doc = try step.migrate(doc)
                doc["version"] = step.from + 1
            }
        } catch {
            return .recovered(from: version, reason: "\(error)")
        }
        let migrated = try decode(doc)
        do {
            try storage.write(Self.backup, bytes)
            try save(migrated)
            try storage.remove(Self.backup)
        } catch DataError.notWritable {
            return .readOnly(migrated)
        } catch {
            try? storage.write(Self.file, bytes)
            return .recovered(from: version, reason: "\(error)")
        }
        return .opened(migrated, migratedFrom: version)
    }

    public func save(_ data: StoredData) throws {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .secondsSince1970
        encoder.outputFormatting = [.sortedKeys]
        try storage.write(Self.file, try encoder.encode(data))
    }

    private func decode(_ doc: Schema.Document) throws -> StoredData {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .secondsSince1970
        do {
            return try decoder.decode(StoredData.self, from: JSONSerialization.data(withJSONObject: doc))
        } catch {
            throw DataError.unreadable("\(error)")
        }
    }
}
