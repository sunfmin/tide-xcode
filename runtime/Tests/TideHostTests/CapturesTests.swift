import Foundation
import TideScene
import XCTest

@testable import TideHost

/// `Captures.write` through a host that stands in for the iOS host's app:
/// no build, no app, so a session can hang on purpose.
@MainActor
final class CapturesTests: XCTestCase {
    /// A host drawing two scenarios in two iPhone variants, whose app does
    /// not answer the `open` of each session `hangs` names, as often as it
    /// names it, until it is launched again.
    final class Hanging: Hosting {
        let platform = HostPlatform.iOS
        let revision = "r1"
        let catalog: Catalog
        var hangs: [String: Int]
        private var hung = false
        private(set) var launches = 1

        init(hangs: [String: Int]) {
            self.hangs = hangs
            let entry = { (id: String) -> JSONValue in
                .object(["id": .string(id), "title": .string(id), "screen": .string("list"), "ends": .string("list"),
                         "steps": .array([]), "expect": .array([]), "failures": .array([])])
            }
            let variants = [Variant("iphone-light", platform: "iPhone", width: 393, height: 852),
                            Variant("iphone-dark", platform: "iPhone", width: 393, height: 852, dark: true)]
            catalog = try! JSONValue.object([
                "abi": .number(Double(Catalog.abi)), "prototype": .string("Tasks"), "screens": .array([.string("list")]),
                "variants": try! JSONValue(encoding: variants), "scenarios": .array([entry("list-empty"), entry("add-item")]),
            ]).decode(Catalog.self)
        }

        func handle(_ command: HostCommand) -> HostReply {
            guard !hung else { return HostReply(error: "the app is hung") }
            switch command.command {
            case .open:
                if let session = command.session, let left = hangs[session], left > 0 {
                    hangs[session] = left - 1
                    hung = true
                    return HostReply(error: "the iOS host's app did not answer within 60 s, in `open`, of session \(session)")
                }
                return HostReply()
            case .capture:
                guard let session = command.session, let path = command.path else { return HostReply(error: "no path") }
                try? FileManager.default.createDirectory(at: URL(fileURLWithPath: path).deletingLastPathComponent(), withIntermediateDirectories: true)
                FileManager.default.createFile(atPath: path, contents: Data("png".utf8))
                let parts = session.split(separator: "-", maxSplits: 1).last.map(String.init) ?? ""
                let variant = catalog.variants.first { parts.hasSuffix($0.id) }!.id
                let scenario = String(parts.dropLast(variant.count + 1))
                var capture = Samples.capture
                (capture.path, capture.session, capture.scenario, capture.variant) = (path, session, scenario, variant)
                return HostReply(capture: capture)
            default:
                return HostReply()
            }
        }

        func watch(_ changed: @escaping @MainActor (ReloadReport) -> Void) {}

        func relaunched() throws -> Relaunch? {
            guard hung else { return nil }
            hung = false
            launches += 1
            return .hung
        }
    }

    private func scratch() -> URL {
        let out = FileManager.default.temporaryDirectory.appendingPathComponent("tide-host-captures-\(UUID().uuidString)")
        addTeardownBlock { try? FileManager.default.removeItem(at: out) }
        return out
    }

    /// A session whose `open` goes unanswered once is drawn again in the
    /// app launched anew: every capture is written, the log names the
    /// retry, and each session's start and end.
    func testASessionThatHangsOnceIsRetriedAndEveryCaptureWritten() throws {
        let host = Hanging(hangs: ["capture-add-item-iphone-light": 1])
        let out = scratch()
        var log: [String] = []
        let manifest = try Captures.write(host, to: out, log: { log.append($0) })
        XCTAssertEqual(manifest.captures.map { "\($0.scenario)/\($0.variant)" },
                       ["list-empty/iphone-light", "list-empty/iphone-dark", "add-item/iphone-light", "add-item/iphone-dark"])
        for capture in manifest.captures { XCTAssertTrue(FileManager.default.fileExists(atPath: capture.path), capture.path) }
        XCTAssertEqual(manifest.crashed, [:])
        XCTAssertEqual(host.launches, 2)
        let said = log.joined(separator: "\n")
        XCTAssertTrue(log.contains { $0.contains("capture-add-item-iphone-light") && $0.contains("retrying it once") }, said)
        XCTAssertTrue(log.contains { $0.hasPrefix("tide-host: session capture-list-empty-iphone-light: scenario list-empty, variant iphone-light, device iPhone: opening") }, said)
        XCTAssertTrue(log.contains { $0.hasPrefix("tide-host: session capture-list-empty-iphone-light: scenario list-empty, variant iphone-light, device iPhone: captured in ") }, said)
    }

    /// A session that hangs again after its retry fails the run, and the
    /// error names the captures that had finished.
    func testASessionThatHangsTwiceFailsNamingTheFinishedCaptures() throws {
        let host = Hanging(hangs: ["capture-add-item-iphone-light": 2])
        var log: [String] = []
        XCTAssertThrowsError(try Captures.write(host, to: scratch(), log: { log.append($0) })) { error in
            let said = "\(error)"
            XCTAssertTrue(said.contains("did not answer within 60 s"), said)
            XCTAssertTrue(said.contains("after retrying it once"), said)
            XCTAssertTrue(said.contains("2 captures finished before it: list-empty (iphone-light, iphone-dark)"), said)
        }
    }
}
