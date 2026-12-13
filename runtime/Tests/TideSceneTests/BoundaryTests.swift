import Foundation
import XCTest

@testable import TideScene

/// The module boundary's golden fixtures (docs/adr/0007-native-host.md):
/// what a library of ABI `Catalog.abi` sends and reads, as the current types
/// encode it, kept under `fixtures/module/abi-<n>/`. A change to a boundary
/// type that encodes otherwise fails here until `Catalog.abi` is raised and
/// the new ABI's fixtures are committed beside the old ones; the host's tests
/// read every ABI in `Catalog.readable` from them.
final class BoundaryTests: XCTestCase {
    static let fixtures = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        .appendingPathComponent("fixtures/module")

    /// Each fixture of the current ABI, by its file name, from `Counter`.
    static func encoded() throws -> [String: Data] {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        let catalog = Catalog(Counter.self)
        var files = ["catalog.json": try encoder.encode(catalog)]
        let started = Module<Counter>.answer(String(decoding: try JSONEncoder().encode(ModuleRequest(.start, scenario: "zero")), as: UTF8.self))
        let requests: [ModuleRequest] = [
            ModuleRequest(.start, scenario: "zero"),
            ModuleRequest(.finish, scenario: "saved"),
            ModuleRequest(.send, run: started.run, action: try JSONValue(encoding: Counter.Action.add(2))),
            ModuleRequest(.advance, run: started.run, milliseconds: 100),
            ModuleRequest(.adopt, run: started.run),
            ModuleRequest(.sent),
        ]
        for request in requests {
            files["request-\(request.op.rawValue).json"] = try encoder.encode(request)
            let reply = Module<Counter>.answer(String(decoding: try JSONEncoder().encode(request), as: UTF8.self))
            files["reply-\(request.op.rawValue).json"] = try encoder.encode(reply)
        }
        let render = RenderRequest(run: started.run!, presentation: Presentation(focus: "count"), variant: catalog.variants[0])
        files["render.json"] = try encoder.encode(render)
        return files
    }

    func testTheBoundaryEncodesAsItsABIsFixtures() throws {
        let dir = BoundaryTests.fixtures.appendingPathComponent("abi-\(Catalog.abi)")
        XCTAssertTrue(Catalog.readable.contains(Catalog.abi), "a host reads the ABI its own TideScene speaks")
        for (name, data) in try BoundaryTests.encoded().sorted(by: { $0.key < $1.key }) {
            let file = dir.appendingPathComponent(name)
            guard let kept = try? Data(contentsOf: file) else {
                try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
                try (data + Data("\n".utf8)).write(to: file)
                XCTFail("wrote \(file.path), the fixture of ABI \(Catalog.abi) it lacked: commit it")
                continue
            }
            XCTAssertEqual(
                String(decoding: kept, as: UTF8.self), String(decoding: data + Data("\n".utf8), as: UTF8.self),
                "the boundary encodes otherwise than \(file.path): raise Catalog.abi (and Catalog.readable) and commit the new ABI's fixtures, or undo the change"
            )
        }
    }
}
