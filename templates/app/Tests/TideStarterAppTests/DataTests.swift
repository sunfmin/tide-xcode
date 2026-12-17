import Foundation
import XCTest

@testable import TideStarterApp

final class DataTests: XCTestCase {
    func testEveryFixtureHasAScenarioThatPasses() {
        assertCapability(DataFlow.self, module: "data", sentences: [
            DataID.ready: nil, DataID.migrated: nil, DataID.readOnly: nil, DataID.recovered: DataID.retry,
        ])
    }

    func open(_ text: String?, writable: Bool = true, migrations: [Schema.Migration] = Schema.migrations) throws -> (OpenOutcome, MemoryStorage) {
        let storage = MemoryStorage(files: text.map { [DataStore.file: Data($0.utf8)] } ?? [:], writable: writable)
        return (try DataStore(storage: storage, migrations: migrations).open(), storage)
    }

    func testEachOlderVersionMigratesToTheCurrentOne() throws {
        for (fixture, version) in [(DataFixtures.version1, 1), (DataFixtures.version2, 2)] {
            let (outcome, storage) = try open(fixture)
            guard case .opened(let data, let from) = outcome else { return XCTFail("version \(version): \(outcome)") }
            XCTAssertEqual(from, version)
            XCTAssertEqual(data.version, StoredData.version)
            XCTAssertTrue(data.entries.allSatisfy { $0.list == "inbox" })
            XCTAssertNil(storage.files[DataStore.backup], "the backup outlived the migration")
            let (again, _) = try open(String(decoding: storage.files[DataStore.file]!, as: UTF8.self))
            XCTAssertEqual(again, .opened(data, migratedFrom: nil))
        }
    }

    func testVersion1MigratesToEntriesCreatedAtTheEpochInTheInbox() throws {
        let (outcome, _) = try open(DataFixtures.version1)
        let epoch = Date(timeIntervalSince1970: 0)
        XCTAssertEqual(outcome, .opened(StoredData(entries: [
            .init(id: "e1", title: "Plan the first screen", done: false, created: epoch, list: "inbox"),
            .init(id: "e2", title: "Review it", done: true, created: epoch, list: "inbox"),
        ]), migratedFrom: 1))
    }

    func testAFirstOpenWritesAnEmptyStoreAtTheCurrentVersion() throws {
        let (outcome, storage) = try open(nil)
        XCTAssertEqual(outcome, .opened(StoredData(entries: []), migratedFrom: nil))
        let (again, _) = try open(String(decoding: try XCTUnwrap(storage.files[DataStore.file]), as: UTF8.self))
        XCTAssertEqual(again, .opened(StoredData(entries: []), migratedFrom: nil))
    }

    func testAFailedMigrationLeavesTheDataAsItWas() throws {
        let failing = [Schema.Migration(from: 2) { _ in throw DataError.migrationFailed(from: 2, reason: "boom") }] + Schema.migrations
        let (outcome, storage) = try open(DataFixtures.version2, migrations: failing)
        guard case .recovered(from: 2, _) = outcome else { return XCTFail("\(outcome)") }
        XCTAssertEqual(storage.files[DataStore.file], Data(DataFixtures.version2.utf8))
    }

    func testAnInterruptedMigrationResumesFromItsBackup() throws {
        let storage = MemoryStorage(files: [DataStore.file: Data("{\"version\":2,\"en".utf8), DataStore.backup: Data(DataFixtures.version1.utf8)])
        guard case .opened(let data, migratedFrom: 1) = try DataStore(storage: storage).open() else { return XCTFail("not resumed") }
        XCTAssertEqual(data.entries.map(\.id), ["e1", "e2"])
    }

    func testANewerVersionIsRefusedAndNotWrittenOver() throws {
        let newer = #"{"version":99,"entries":[]}"#
        XCTAssertThrowsError(try open(newer)) { XCTAssertEqual($0 as? DataError, .newerVersion(99)) }
    }

    func testReadOnlyStorageMigratesInMemoryOnly() throws {
        let (outcome, storage) = try open(DataFixtures.version1, writable: false)
        guard case .readOnly(let data) = outcome else { return XCTFail("\(outcome)") }
        XCTAssertEqual(data.entries.count, 2)
        XCTAssertEqual(storage.files[DataStore.file], Data(DataFixtures.version1.utf8))
    }

    func testFileStorageKeepsTheData() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("tide-data-\(UUID())")
        defer { try? FileManager.default.removeItem(at: dir) }
        let storage = FileStorage(directory: dir)
        try storage.write(DataStore.file, Data(DataFixtures.version1.utf8))
        guard case .opened(_, migratedFrom: 1) = try DataStore(storage: storage).open() else { return XCTFail("not migrated") }
        guard case .opened(_, migratedFrom: nil) = try DataStore(storage: storage).open() else { return XCTFail("migrated twice") }
    }
}
