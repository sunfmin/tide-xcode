import Foundation
import SwiftUI
import XCTest

@testable import TideScene

/// A prototype small enough to work by hand: a counter whose `save` takes
/// the fixtures' latency and answers their outcome.
enum Counter: Prototype {
    struct State: Codable, Equatable {
        var count = 0
        var saved: [String] = []
    }

    enum Action: Codable, Equatable {
        case add(Int)
        case save
        case saved(String)
    }

    struct Fixtures: Codable, Equatable {
        var latency = 100
    }

    static let name = "Counter"

    static let scenarios = [
        Scenario<Counter>("zero", "Zero", state: State(), fixtures: Fixtures()),
        Scenario<Counter>(
            "saved", "Saved twice", state: State(), fixtures: Fixtures(),
            steps: [.send(.add(2)), .send(.save), .send(.save), .advance(100)],
            expect: [.screen("counter"), .items(role: "save", ids: ["save-1", "save-2"]), .shows("count"), .hides("none")]
        ),
    ]

    static func screen(of state: State) -> String { "counter" }

    static func semantics(of state: State) -> [SemanticItem] {
        [SemanticItem("count", role: "title", label: "\(state.count)")] + state.saved.map { SemanticItem($0, role: "save", label: $0) }
    }

    static func reduce(_ state: inout State, _ action: Action, _ world: inout World<Action, Fixtures>) {
        switch action {
        case .add(let n): state.count += n
        case .save: world.schedule(.saved(world.makeID("save")), after: world.fixtures.latency)
        case .saved(let id): state.saved.append(id)
        }
    }

    static func view(_ state: State, send: @escaping (Action) -> Void) -> some View {
        Text("\(state.count)").semantic("count")
    }
}

final class SceneTests: XCTestCase {
    func testScheduledWorkFallsDueInOrderAtItsTime() {
        var run = Counter.scenarios[0].start
        run.send(.save)
        run.send(.save)
        run.advance(99)
        XCTAssertEqual(run.state.saved, [])
        XCTAssertEqual(run.world.pending.map(\.due), [100, 100])
        run.advance(1)
        XCTAssertEqual(run.state.saved, ["save-1", "save-2"])
        XCTAssertEqual(run.world.now, 100)
        XCTAssertEqual(run.world.date, Date(timeIntervalSince1970: 1_767_258_000.1))
    }

    func testAnEarlierDueTimeGoesFirst() {
        var world = World<Counter.Action, Counter.Fixtures>(fixtures: .init())
        world.schedule(.add(1), after: 50)
        world.schedule(.add(2), after: 10)
        world.schedule(.add(3), after: -5)
        XCTAssertEqual(world.pending.map(\.due), [0, 10, 50])
    }

    func testAScenarioReportsEachExpectationThatFails() {
        XCTAssertEqual(Counter.scenarios[1].failures(), [])
        var scenario = Counter.scenarios[1]
        scenario.expect = [.screen("other"), .items(role: "save", ids: []), .shows("none"), .hides("count")]
        XCTAssertEqual(scenario.failures(), [
            "screen is counter, not other",
            "save items are [\"save-1\", \"save-2\"], not []",
            "none is not shown",
            "count is shown",
        ])
        scenario.expect = []
        scenario.scroll = "save-2"
        XCTAssertEqual(scenario.failures(), [])
        scenario.scroll = "save-3"
        XCTAssertEqual(scenario.failures(), ["save-3 is not shown"], "nothing to scroll to")
    }

    func testStepsAndExpectationsReadAsOneKeyNamingTheirCase() throws {
        let json = #"[{"send":{"add":{"_0":3}}},{"advance":250}]"#
        let steps = try JSONDecoder().decode([Step<Counter.Action>].self, from: Data(json.utf8))
        XCTAssertEqual(steps, [.send(.add(3)), .advance(250)])
        let expectations: [Expectation] = [.screen("a"), .items(role: "row", ids: ["x"]), .shows("b"), .hides("c")]
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        let encoded = String(decoding: try encoder.encode(expectations), as: UTF8.self)
        XCTAssertEqual(encoded, #"[{"screen":"a"},{"items":{"ids":["x"],"role":"row"}},{"shows":"b"},{"hides":"c"}]"#)
        XCTAssertEqual(try JSONDecoder().decode([Expectation].self, from: Data(encoded.utf8)), expectations)
        XCTAssertThrowsError(try JSONDecoder().decode(Step<Counter.Action>.self, from: Data(#"{"send":{},"advance":1}"#.utf8)))
    }

    func testTheModuleAnswersEachOpAndRefusesWhatItCannotRead() throws {
        func ask(_ request: ModuleRequest) throws -> ModuleReply {
            Module<Counter>.answer(String(decoding: try JSONEncoder().encode(request), as: UTF8.self))
        }
        let started = try ask(ModuleRequest(.start, scenario: "zero"))
        XCTAssertEqual(started.screen, "counter")
        let sent = try ask(ModuleRequest(.send, run: started.run, action: .object(["save": .object([:])])))
        XCTAssertEqual(try sent.run!.decode(Run<Counter>.self).world.pending.count, 1)
        let advanced = try ask(ModuleRequest(.advance, run: sent.run, milliseconds: 100))
        XCTAssertEqual(advanced.semantics?.last, SemanticItem("save-1", role: "save", label: "save-1"))
        XCTAssertEqual(try ask(ModuleRequest(.adopt, run: advanced.run)).run, advanced.run)
        XCTAssertEqual(try ask(ModuleRequest(.finish, scenario: "saved")).semantics?.count, 3)
        XCTAssertEqual(try ask(ModuleRequest(.start, scenario: "x")).error, "no scenario x in Counter; scenarios are zero, saved")
        XCTAssertEqual(try ask(ModuleRequest(.send, run: started.run)).error, "send takes an action")
        XCTAssertEqual(try ask(ModuleRequest(.adopt)).error, "adopt takes a run")
        XCTAssertEqual(try ask(ModuleRequest(.adopt, run: .object(["state": .object([:])]))).error,
                       "the run does not read as Counter's state: no count at state")
        XCTAssertEqual(try ask(ModuleRequest(.send, run: started.run, action: .string("fly"))).error?
            .hasPrefix("the action is not one of Counter's: Expected to decode Dictionary"), true)
        XCTAssertNotNil(Module<Counter>.answer("not json").error)
    }

    func testTheCatalogIsTheScenariosAsData() throws {
        let catalog = Catalog(Counter.self)
        XCTAssertEqual(catalog.screens, ["counter"])
        XCTAssertEqual(catalog.variants, Variant.standard)
        XCTAssertEqual(catalog.scenarios[1].steps.last, .object(["advance": .number(100)]))
        XCTAssertEqual(catalog.scenarios.map(\.failures), [[], []])
        let read = try JSONDecoder().decode(Catalog.self, from: JSONEncoder().encode(catalog))
        XCTAssertEqual(read, catalog)
        let json = try JSONDecoder().decode(JSONValue.self, from: Data(#"[null,true,1.5,"s",{"k":[]}]"#.utf8))
        XCTAssertEqual(json, .array([.null, .bool(true), .number(1.5), .string("s"), .object(["k": .array([])])]))
        XCTAssertEqual(String(decoding: try JSONEncoder().encode(json), as: UTF8.self), #"[null,true,1.5,"s",{"k":[]}]"#)
    }

    /// A variant's layout direction is its locale's language's, whatever
    /// the region.
    func testAVariantsLayoutDirectionIsItsLocales() {
        func direction(_ locale: String) -> LayoutDirection {
            Variant("x", platform: "Mac", width: 1, height: 1, locale: locale).layoutDirection
        }
        for locale in ["ar", "ar_SA", "ar-EG", "he", "fa_IR", "ur"] { XCTAssertEqual(direction(locale), .rightToLeft, locale) }
        for locale in ["en", "en_US", "zh-Hans", "ja", "en_SA"] { XCTAssertEqual(direction(locale), .leftToRight, locale) }
    }

    /// A variant's calendar is the one its locale's region counts years in.
    func testAVariantsCalendarIsItsLocales() {
        func calendar(_ locale: String) -> Calendar.Identifier {
            Variant("x", platform: "Mac", width: 1, height: 1, locale: locale).calendar.identifier
        }
        XCTAssertEqual(["th", "fa", "ar_SA"].map(calendar), [.buddhist, .persian, .islamicUmmAlQura])
        for locale in ["en", "ja", "ar", "he", "ur"] { XCTAssertEqual(calendar(locale), .gregorian, locale) }
    }

    /// ADR 0002: a variant's platform alone picks its host. The table is
    /// fixtures/platforms.json, which tide-xcode's own test reads too.
    func testAVariantsPlatformAlonePicksItsTargetAndHost() throws {
        let fixture = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("fixtures/platforms.json")
        struct Row: Decodable { var device: String; var target: String; var host: String }
        struct Table: Decodable { var devices: [Row] }
        let rows = try JSONDecoder().decode(Table.self, from: Data(contentsOf: fixture)).devices
        XCTAssertEqual(rows.map(\.device).sorted(), Variant.devices.keys.sorted())
        for row in rows {
            let variant = Variant("v", platform: row.device, width: 1, height: 1)
            XCTAssertEqual(variant.target, row.target)
            XCTAssertEqual(variant.host?.rawValue, row.host)
        }
        // Neither size, name nor locale makes an iPhone variant a Mac one.
        let phoneAtMacSize = Variant("mac-light", platform: "iPhone", width: 1024, height: 720)
        XCTAssertEqual(phoneAtMacSize.refusal(on: .macOS),
                       "variant mac-light is an iPhone screen, and only an iOS host renders iOS: the macOS host renders macOS alone. Select a Mac variant here, or run this one on the iOS host (`tide-host serve --platform iOS`)")
        XCTAssertNil(phoneAtMacSize.refusal(on: .iOS))
        XCTAssertEqual(Variant("w", platform: "watch", width: 1, height: 1).refusal(on: .macOS),
                       "variant w names the platform `watch`, none of Mac, iPad, iPhone, iPhone Duo: its platform alone picks the host that renders it")
        XCTAssertEqual(Variant("m", platform: "Mac", width: 1, height: 1, textSize: "xxxLarge").refusal(on: .macOS),
                       "variant m asks macOS for the text size xxxLarge, which it would not take: macOS has no Dynamic Type, so a Mac variant keeps `large`")
        XCTAssertNil(Variant.standard.first { $0.platform == "Mac" }!.refusal(on: .macOS))
        XCTAssertEqual(Variant.standard.filter { $0.host == .macOS }.map(\.id), ["mac-light", "mac-dark"])
        XCTAssertEqual(Variant("x", platform: "iPhone", width: 1, height: 1, textSize: "accessibility3").dynamicTypeSize, .accessibility3)
        XCTAssertEqual(Variant("x", platform: "iPhone", width: 1, height: 1, textSize: "huge").dynamicTypeSize, .large)
    }
}
