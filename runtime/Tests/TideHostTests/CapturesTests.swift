import Foundation
import TideScene
import XCTest

@testable import TideHost

/// `Captures.write` through a host that stands in for the iOS host's app:
/// no build, no app, so a session can hang on purpose.
@MainActor
final class CapturesTests: XCTestCase {
    /// A frame scrolled to an item says what the innermost container showing
    /// it leaves out, beside a grid that leaves out more; one that shows all,
    /// or no item shown, says what the one leaving out most does.
    func testAFrameScrolledToAnItemSaysWhatItsContainerLeavesOut() {
        let grid = Beyond.Left(shown: CGRect(x: 0, y: 0, width: 880, height: 560), above: 0, below: 486)
        let form = Beyond.Left(shown: CGRect(x: 520, y: 0, width: 360, height: 560), above: 208, below: 0)
        let note = CGRect(x: 540, y: 400, width: 320, height: 80)
        XCTAssertEqual(Beyond([grid, form], showing: note), Beyond([form]))
        XCTAssertEqual(Beyond([grid, form], showing: nil), Beyond([grid]))
        var whole = form
        whole.above = 0
        XCTAssertEqual(Beyond([grid, whole], showing: note), Beyond([grid]))
        XCTAssertNil(Beyond([whole], showing: note))
        // Takt's score pages, a sideways row under a list that fits: the
        // width past the right edge is named, the height none.
        let pages = Beyond.Left(shown: CGRect(x: 0, y: 600, width: 1032, height: 400), above: 0, below: 0, left: 0, right: 4800.4)
        let beyond = Beyond([whole, pages], showing: nil)
        XCTAssertEqual(beyond.map { [$0.above, $0.below, $0.left, $0.right] }, [0, 0, 0, 4800])
        XCTAssertEqual(Beyond([grid, pages], showing: nil).map { [$0.above, $0.below, $0.left, $0.right] }, [0, 486, 0, 4800])
        XCTAssertNil(Beyond([grid], showing: nil)?.left, "a list that scrolls only down names no width")
        // Where each sideways one stands, whichever the frame scrolled to.
        XCTAssertEqual(Beyond.sideways([grid, form, pages]), [[0, 600, 1032, 400]])
        XCTAssertNil(Beyond.sideways([grid, form]))
    }

    /// A host drawing two scenarios in two iPhone variants, a third left out
    /// as its runtime draws every text size as Large, whose app does not
    /// answer the `open` of each session `hangs` names, as often as it
    /// names it, until it is launched again.
    final class Hanging: Hosting {
        let platform = HostPlatform.iOS
        let revision = "r1"
        let catalog: Catalog
        var hangs: [String: Int]
        /// The variants whose runs the library cannot read.
        var unreadable: Set<String> = []
        private(set) var opened = 0
        /// The scenario and variant of each session opened, and the variants
        /// drawn in an app started in their language.
        private(set) var drawn: [String] = []
        var spoken: Set<String> = []
        func language(for variant: Variant) -> String? { spoken.contains(variant.id) ? variant.locale : nil }
        private var hung = false
        private(set) var launches = 1

        private let relaunches: Bool
        /// Whether its app ended, rather than hung, when it did not answer.
        private let ends: Bool

        init(hangs: [String: Int], relaunches: Bool = true, ends: Bool = false, more: [Variant] = []) {
            self.relaunches = relaunches
            self.ends = ends
            self.hangs = hangs
            let entry = { (id: String) -> JSONValue in
                .object(["id": .string(id), "title": .string(id), "screen": .string("list"), "ends": .string("list"),
                         "steps": .array([]), "expect": .array([]), "failures": .array([])])
            }
            let variants = [Variant("iphone-light", platform: "iPhone", width: 393, height: 852),
                            Variant("iphone-dark", platform: "iPhone", width: 393, height: 852, dark: true),
                            Variant("iphone-xxl", platform: "iPhone", width: 393, height: 852, textSize: "xxxLarge")] + more
            catalog = try! JSONValue.object([
                "abi": .number(Double(Catalog.abi)), "prototype": .string("Tasks"), "screens": .array([.string("list")]),
                "variants": try! JSONValue(encoding: variants), "scenarios": .array([entry("list-empty"), entry("add-item")]),
            ]).decode(Catalog.self)
        }

        func handle(_ command: HostCommand) -> HostReply {
            guard !hung else { return HostReply(error: "the app is hung") }
            switch command.command {
            case .open:
                opened += 1
                drawn.append("\(command.scenario ?? "")/\(command.variant ?? "")")
                if let variant = command.variant, unreadable.contains(variant) {
                    return HostReply(error: "error loading: \(LoadedModule.unreadable)")
                }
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
            case .catalog:
                var reply = HostReply()
                reply.runtime = Samples.runtime
                return reply
            default:
                return HostReply()
            }
        }

        func watch(_ changed: @escaping @MainActor (ReloadReport) -> Void) {}

        /// A crash of its own each time, at the frame `crashes` gives.
        var stopped: Stop? {
            !hung ? nil : ends ? .ended(CrashReport(exception: "EXC_BREAKPOINT", frames: [crashes(opened)], own: [crashes(opened)], path: "/r\(opened).ips")) : .hung
        }
        var crashes: (Int) -> String = { "Screen\($0).body (TasksScenes)" }

        func relaunch() throws {
            guard relaunches else { throw HostError.load("no launch") }
            hung = false
            launches += 1
        }
    }

    private func scratch() -> URL {
        let out = FileManager.default.temporaryDirectory.appendingPathComponent("tide-host-captures-\(UUID().uuidString)")
        addTeardownBlock { try? FileManager.default.removeItem(at: out) }
        return out
    }

    /// The app is started once in each language, of each device: what it
    /// draws in one comes before the next. The manifest lists the captures
    /// as if it drew all in one.
    func testTheVariantsOfALanguageAreDrawnTogetherAndListedInTheirPlace() throws {
        let hindi = Variant("iphone-hi", platform: "iPhone", width: 393, height: 852, locale: "hi")
        let host = Hanging(hangs: [:], more: [hindi, Variant("iphone-last", platform: "iPhone", width: 393, height: 852)])
        host.spoken = ["iphone-hi"]
        let manifest = try Captures.write(host, to: scratch(), log: { _ in })
        let first = ["iphone-light", "iphone-dark", "iphone-last"], scenarios = ["list-empty", "add-item"]
        XCTAssertEqual(host.drawn, scenarios.flatMap { scenario in first.map { "\(scenario)/\($0)" } } + scenarios.map { "\($0)/iphone-hi" })
        XCTAssertEqual(manifest.captures.map { "\($0.scenario)/\($0.variant)" }, scenarios.flatMap { scenario in
            ["iphone-light", "iphone-dark", "iphone-hi", "iphone-last"].map { "\(scenario)/\($0)" }
        })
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
        XCTAssertEqual(manifest.uncovered.map(\.variant), ["iphone-xxl"])
        XCTAssertEqual(host.launches, 2)
        let marks = log.compactMap { try? JSONDecoder().decode(Mark.self, from: Data($0.utf8)) }
        XCTAssertEqual(marks.map(\.drawn), [0, 1, 2, 3, 4], "each capture is counted as it is drawn, a retried one once")
        XCTAssertTrue(marks.allSatisfy { $0.phase == .draw && $0.total == 4 }, "\(marks)")
        let said = log.joined(separator: "\n")
        XCTAssertTrue(log.contains { $0.contains("capture-add-item-iphone-light") && $0.contains("retrying it once") }, said)
        XCTAssertTrue(log.contains { $0.hasPrefix("tide-host: session capture-list-empty-iphone-light: scenario list-empty, variant iphone-light, device iPhone: opening") }, said)
        XCTAssertTrue(log.contains { $0.hasPrefix("tide-host: session capture-list-empty-iphone-light: scenario list-empty, variant iphone-light, device iPhone: captured in ") }, said)
    }

    /// One device class after another, every scenario in each: the iOS host
    /// leases one simulator at a time (docs/adr/0074-simulators-from-simhangar.md).
    /// A scenario whose drawing crashed the app twice is drawn in no class after.
    func testEachDeviceClassIsDrawnWholeBeforeTheNext() throws {
        let iPad = Variant("ipad-light", platform: "iPad", width: 820, height: 1180)
        let manifest = try Captures.write(Hanging(hangs: [:], more: [iPad]), to: scratch(), log: { _ in })
        XCTAssertEqual(manifest.captures.map { "\($0.scenario)/\($0.variant)" },
                       ["list-empty/iphone-light", "list-empty/iphone-dark", "add-item/iphone-light", "add-item/iphone-dark",
                        "list-empty/ipad-light", "add-item/ipad-light"])
        let ended = try Captures.write(Hanging(hangs: ["capture-list-empty-iphone-dark": 2], ends: true, more: [iPad]), to: scratch(), log: { _ in })
        XCTAssertEqual(ended.captures.map { "\($0.scenario)/\($0.variant)" },
                       ["list-empty/iphone-light", "add-item/iphone-light", "add-item/iphone-dark", "add-item/ipad-light"])
        XCTAssertEqual(Array(ended.crashed.keys), ["list-empty"])
        let unlaunched = try Captures.write(Hanging(hangs: ["capture-add-item-iphone-light": 1], relaunches: false, more: [iPad]), to: scratch(), log: { _ in })
        XCTAssertEqual(unlaunched.captures.map(\.variant), ["iphone-light", "iphone-dark"])
        XCTAssertEqual(unlaunched.crashed.keys.sorted(), ["add-item", "list-empty"], "list-empty lacks its iPad capture")
    }

    /// A crash that does not come again costs nothing, and is told; one that
    /// another scenario's crash repeats is the app's at once, not drawn again.
    func testACrashIsDrawnOnceMoreUnlessItIsKnown() throws {
        func crashes(_ host: Hanging) throws -> (Captures.Manifest, [String]) {
            var log: [String] = []
            let manifest = try Captures.write(host, to: scratch(), log: { log.append($0) })
            return (manifest, log.compactMap { try? JSONDecoder().decode(Mark.self, from: Data($0.utf8)) }.compactMap(\.crash))
        }
        let (once, told) = try crashes(Hanging(hangs: ["capture-add-item-iphone-light": 1], ends: true))
        XCTAssertEqual([once.captures.count, once.crashed.count], [4, 0])
        XCTAssertEqual(told, ["scenario add-item, variant iphone-light, iPhone: crashed the iOS host, drawing it once more: "
            + "EXC_BREAKPOINT; crashed thread: Screen3.body (TasksScenes); report: /r3.ips"])
        let host = Hanging(hangs: ["capture-list-empty-iphone-light": 9, "capture-add-item-iphone-light": 9], ends: true)
        host.crashes = { _ in "Row.body (TasksScenes)" }
        let (alike, said) = try crashes(host)
        XCTAssertEqual(host.opened, 3, "list-empty twice, add-item once: \(said)")
        XCTAssertEqual(alike.crashed.keys.sorted(), ["add-item", "list-empty"])
        XCTAssertEqual(said.map { $0.contains("again: the crash is the app's, at `Row.body (TasksScenes)`") }, [false, true, true], "\(said)")
    }

    /// With scenarios named, only those are drawn and counted; one the
    /// prototype does not declare is refused, naming those it does, with
    /// nothing drawn.
    func testOnlyTheScenariosNamedAreDrawn() throws {
        var log: [String] = []
        let manifest = try Captures.write(Hanging(hangs: [:]), to: scratch(), scenarios: ["add-item"], log: { log.append($0) })
        XCTAssertEqual(manifest.captures.map { "\($0.scenario)/\($0.variant)" }, ["add-item/iphone-light", "add-item/iphone-dark"])
        let marks = log.compactMap { try? JSONDecoder().decode(Mark.self, from: Data($0.utf8)) }
        XCTAssertTrue(!marks.isEmpty && marks.allSatisfy { $0.total == 2 }, "\(marks)")
        let host = Hanging(hangs: [:])
        XCTAssertThrowsError(try Captures.write(host, to: scratch(), scenarios: ["add-item", "ad-item"], log: { _ in })) {
            XCTAssertTrue("\($0)".contains("`ad-item`") && "\($0)".contains("list-empty, add-item"), "\($0)")
        }
        XCTAssertEqual(host.opened, 0)
    }

    /// A session that hangs again after its retry costs itself alone: its
    /// scenario is named with the session's log line, every other capture
    /// of the run written, the scenario's other variants among them.
    func testASessionThatHangsTwiceCostsOnlyItself() throws {
        let host = Hanging(hangs: ["capture-list-empty-iphone-light": 2])
        let manifest = try Captures.write(host, to: scratch(), log: { _ in })
        XCTAssertEqual(manifest.captures.map { "\($0.scenario)/\($0.variant)" },
                       ["list-empty/iphone-dark", "add-item/iphone-light", "add-item/iphone-dark"])
        XCTAssertEqual(Array(manifest.crashed.keys), ["list-empty"])
        let why = manifest.crashed["list-empty"] ?? ""
        for part in ["session capture-list-empty-iphone-light: scenario list-empty, variant iphone-light, device iPhone", "did not answer within 60 s", "after retrying it once"] {
            XCTAssertTrue(why.contains(part), why)
        }
        XCTAssertEqual(host.launches, 3)
    }

    /// A variant the project's library cannot read a run of, one of a
    /// device its older `TideScene` does not know, is left out of every
    /// scenario, with the upgrade that draws it; the rest are drawn.
    func testAVariantTheLibraryCannotReadIsLeftOutNamingTheUpgrade() throws {
        let host = Hanging(hangs: [:])
        host.unreadable = ["iphone-dark"]
        let manifest = try Captures.write(host, to: scratch(), log: { _ in })
        XCTAssertEqual(manifest.captures.map { "\($0.scenario)/\($0.variant)" }, ["list-empty/iphone-light", "add-item/iphone-light"])
        XCTAssertEqual(manifest.crashed, [:])
        XCTAssertEqual(manifest.uncovered.map(\.variant), ["iphone-xxl", "iphone-dark"])
        XCTAssertTrue(manifest.uncovered[1].reason.contains("tide-xcode upgrade"), manifest.uncovered[1].reason)
        XCTAssertEqual(host.opened, 3, "asked once, then left out of the next scenario")
        XCTAssertEqual(host.launches, 1)
    }

    /// A host that does not launch again keeps what it drew: the scenarios
    /// left are named with why, and with nothing drawn the run fails.
    func testAHostThatDoesNotLaunchAgainKeepsWhatItDrew() throws {
        let host = Hanging(hangs: ["capture-add-item-iphone-light": 1], relaunches: false)
        let manifest = try Captures.write(host, to: scratch(), log: { _ in })
        XCTAssertEqual(manifest.captures.map(\.scenario), ["list-empty", "list-empty"])
        XCTAssertEqual(Array(manifest.crashed.keys), ["add-item"], "the scenario drawn whole is owed nothing")
        XCTAssertTrue(manifest.crashed["add-item"]?.contains("no launch") == true, "\(manifest.crashed)")
        XCTAssertThrowsError(try Captures.write(Hanging(hangs: ["capture-list-empty-iphone-light": 1], relaunches: false), to: scratch(), log: { _ in }))
    }
}
