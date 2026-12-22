import Foundation
import XCTest

@testable import TideHost

/// The copies `measure` keeps in the user's cache stay bounded: each run
/// removes every other copy whose project is gone, unused past a week, or
/// past the newest `MeasureCache.limit`; a copy from before copies named
/// their project goes once unused for an hour.
final class MeasureCacheTests: XCTestCase {
    var directory: URL!
    var projects: URL!
    let files = FileManager.default

    override func setUp() {
        let root = files.temporaryDirectory.appendingPathComponent("tide-measure-cache-\(UUID().uuidString)")
        directory = root.appendingPathComponent("measure")
        projects = root.appendingPathComponent("projects")
        try? files.createDirectory(at: projects, withIntermediateDirectories: true)
    }

    override func tearDown() { try? files.removeItem(at: directory.deletingLastPathComponent()) }

    /// A project directory: `there` whether it exists.
    func project(_ name: String, there: Bool = true) throws -> String {
        let path = projects.appendingPathComponent(name).path
        if there { try files.createDirectory(atPath: path, withIntermediateDirectories: true) }
        return path
    }

    /// A project directory that exists, and a copy of it used `ago` seconds before `now`.
    func copy(_ tag: String, of source: String?, usedAgo ago: TimeInterval, now: Date) throws {
        let entry = directory.appendingPathComponent(tag)
        try files.createDirectory(at: entry.appendingPathComponent("App"), withIntermediateDirectories: true)
        try Data("x".utf8).write(to: entry.appendingPathComponent("App/Package.swift"))
        if let source { try MeasureCache.record(entry, source: source, now: now.addingTimeInterval(-ago)) }
        try files.setAttributes([.modificationDate: now.addingTimeInterval(-ago)], ofItemAtPath: entry.path)
    }

    func left() throws -> [String] { try files.contentsOfDirectory(atPath: directory.path).sorted() }

    func testACopyWhoseProjectIsGoneIsRemovedAndOneWhoseProjectIsThereIsKept() throws {
        let now = Date()
        try copy("aaaa", of: try project("there"), usedAgo: 60, now: now)
        try copy("bbbb", of: try project("gone", there: false), usedAgo: 1, now: now)
        try copy("cccc", of: try project("also-gone", there: false), usedAgo: 0, now: now)
        MeasureCache.evict(directory, keeping: "cccc", now: now)
        XCTAssertEqual(try left(), ["aaaa", "cccc"])
    }

    func testACopyUnusedForAWeekIsRemoved() throws {
        let now = Date()
        let source = try project("p")
        try copy("old0", of: source, usedAgo: MeasureCache.unused + 60, now: now)
        try copy("new0", of: source, usedAgo: MeasureCache.unused - 60, now: now)
        MeasureCache.evict(directory, keeping: "none", now: now)
        XCTAssertEqual(try left(), ["new0"])
    }

    func testACopyThatNamesNoProjectGoesOnceUnusedForAnHour() throws {
        let now = Date()
        try copy("lgc1", of: nil, usedAgo: MeasureCache.legacy + 60, now: now)
        try copy("lgc2", of: nil, usedAgo: 60, now: now)
        MeasureCache.evict(directory, keeping: "none", now: now)
        XCTAssertEqual(try left(), ["lgc2"])
    }

    /// Another `measure` evicts while this one records: it reads the name
    /// before or the name after, never a file emptied to be written, which
    /// names no project and would have it remove a copy in use.
    func testACopyRecordedAgainIsNeverSeenHalfNamed() throws {
        let now = Date()
        let source = try project("p")
        try copy("aaaa", of: source, usedAgo: 60, now: now)
        let marker = directory.appendingPathComponent("aaaa/.tide-measure-source")
        let reader = try FileHandle(forReadingFrom: marker)
        defer { try? reader.close() }
        try MeasureCache.record(directory.appendingPathComponent("aaaa"), source: "/another", now: now)
        XCTAssertEqual(try reader.readToEnd(), Data(source.utf8))
        XCTAssertEqual(try String(contentsOf: marker, encoding: .utf8), "/another")
    }

    func testOnlyTheNewestLimitCopiesAreKept() throws {
        let now = Date()
        let source = try project("p")
        let tags = (0..<(MeasureCache.limit + 3)).map { String(format: "t%03d", $0) }
        for (i, tag) in tags.enumerated() { try copy(tag, of: source, usedAgo: TimeInterval(i * 60), now: now) }
        MeasureCache.evict(directory, keeping: tags.last!, now: now)
        // The newest limit - 1, and the one this run uses, however old.
        XCTAssertEqual(try left(), (Array(tags.prefix(MeasureCache.limit - 1)) + [tags.last!]).sorted())
    }
}
