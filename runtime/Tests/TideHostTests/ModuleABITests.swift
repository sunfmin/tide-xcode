import Foundation
import TideScene
import XCTest

@testable import TideHost

/// A library's describe that speaks module ABI 1, below what this host reads.
private func describeABI1() -> UnsafeMutablePointer<CChar> { strdup(#"{"abi": 1, "prototype": "Old"}"#)! }
private func describeABI99() -> UnsafeMutablePointer<CChar> { strdup(#"{"abi": 99}"#)! }
private func unused(_ r: UnsafePointer<CChar>) -> UnsafeMutablePointer<CChar> { strdup("{}")! }
private func unusedRender(_ v: UnsafeMutableRawPointer?, _ r: UnsafePointer<CChar>) -> UnsafeMutableRawPointer? { nil }
private func freeText(_ p: UnsafeMutablePointer<CChar>) { free(p) }

/// The host's side of the module boundary: it reads every ABI in
/// `Catalog.readable`, from the fixtures TideScene's tests hold the types
/// to, and refuses a library of another with a typed fault.
@MainActor
final class ModuleABITests: XCTestCase {
    static let fixtures = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        .appendingPathComponent("fixtures/module")

    func testTheHostReadsEveryFixtureOfEachABIItReads() throws {
        let decoder = JSONDecoder()
        for abi in Catalog.readable {
            let dir = ModuleABITests.fixtures.appendingPathComponent("abi-\(abi)")
            let names = try FileManager.default.contentsOfDirectory(atPath: dir.path).filter { $0.hasSuffix(".json") }.sorted()
            XCTAssertTrue(names.contains("catalog.json"), "\(dir.path) holds no catalog.json")
            for name in names {
                let data = try Data(contentsOf: dir.appendingPathComponent(name))
                switch name {
                case "catalog.json": XCTAssertEqual(try decoder.decode(Catalog.self, from: data).abi, abi)
                case "render.json": _ = try decoder.decode(RenderRequest.self, from: data)
                case _ where name.hasPrefix("request-"): _ = try decoder.decode(ModuleRequest.self, from: data)
                case _ where name.hasPrefix("reply-"): XCTAssertNil(try decoder.decode(ModuleReply.self, from: data).error, name)
                default: XCTFail("\(name) is no fixture of the boundary")
                }
            }
        }
    }

    func testALibraryOfAnotherABIIsRefusedWithATypedFault() throws {
        for (describe, library) in [(describeABI1 as @convention(c) () -> UnsafeMutablePointer<CChar>, 1), (describeABI99, 99)] {
            XCTAssertThrowsError(try LoadedModule(describe: describe, call: unused, render: unusedRender, free: freeText, from: "old")) { error in
                guard case HostError.moduleABI(let fault) = error else { return XCTFail("\(error)") }
                XCTAssertEqual(fault, ModuleFault(library: library, host: Catalog.readable))
                let json = try! JSONSerialization.jsonObject(with: JSONEncoder().encode(fault)) as! [String: Any]
                XCTAssertEqual(json["fault"] as? String, "module_abi")
                XCTAssertEqual(json["library"] as? Int, library)
                XCTAssertEqual(json["host"] as? [Int], [Catalog.readable.lowerBound, Catalog.readable.upperBound])
            }
        }
    }
}
