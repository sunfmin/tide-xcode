import SwiftUI
import XCTest

@testable import TideScene

/// A prototype whose one scenario holds the locale it was built in, as an
/// app's sample reads it.
private enum Greeting: Prototype {
    struct Fixtures: Codable, Equatable {}
    static let name = "Greeting"
    static var scenarios: [Scenario<Greeting>] {
        [Scenario("hello", "Hello", state: SampleLocale.current ?? "source", fixtures: Fixtures(), expect: [.shows("greeting")])]
    }
    static func screen(of state: String) -> String { "greeting" }
    static func semantics(of state: String) -> [SemanticItem] { [SemanticItem("greeting", role: "title", label: state)] }
    static func reduce(_ state: inout String, _ action: String, _ world: inout World<String, Fixtures>) {}
    @MainActor static func view(_ state: String, send: @escaping (String) -> Void) -> Text { Text(verbatim: state) }
}

final class SampleLocaleTests: XCTestCase {
    func testAScenarioStartsAndFinishesInTheLocaleAsked() throws {
        func label(_ request: ModuleRequest) throws -> String? {
            Module<Greeting>.answer(String(decoding: try JSONEncoder().encode(request), as: UTF8.self)).semantics?.first?.label
        }
        XCTAssertEqual(try label(ModuleRequest(.start, scenario: "hello", locale: "cs_CZ")), "cs_CZ")
        XCTAssertEqual(try label(ModuleRequest(.finish, scenario: "hello", locale: "ja_JP")), "ja_JP")
        XCTAssertEqual(try label(ModuleRequest(.start, scenario: "hello")), "source", "no locale: the source language's")
        XCTAssertNil(SampleLocale.current, "the locale is the building's alone")
    }

    func testWordsALocaleLacksAreTheSourcesKey() {
        let bundle = Bundle(for: SampleLocaleTests.self)
        SampleLocale.building(in: "cs_CZ") {
            XCTAssertEqual(SampleLocale.words("Buy oat milk", bundle: bundle), "Buy oat milk")
        }
    }
}
