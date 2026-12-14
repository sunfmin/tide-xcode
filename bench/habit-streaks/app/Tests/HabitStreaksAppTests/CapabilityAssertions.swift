import Foundation
import TideScene
import HabitStreaksApp
import XCTest

/// What every capability module's flow holds to (`tide-xcode help modules`):
/// each scenario meets its expectations, and one runs on each fixture,
/// `<module>-<fixture>`.
func assertCapability<P: Prototype>(_ flow: P.Type, module: String, file: StaticString = #filePath, line: UInt = #line) {
    for scenario in P.scenarios {
        XCTAssertEqual(scenario.failures(), [], scenario.id, file: file, line: line)
    }
    let ids = Set(P.scenarios.map(\.id))
    XCTAssertEqual(ids.count, P.scenarios.count, "scenario IDs repeat", file: file, line: line)
    for fixture in FixtureCase.allCases {
        XCTAssertTrue(ids.contains("\(module)-\(fixture.rawValue)"), "no scenario on the \(fixture.rawValue) fixture", file: file, line: line)
    }
}

/// The text of a file of the project, by its path from the project's root.
func projectFile(_ path: String) throws -> Data {
    let root = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    return try Data(contentsOf: root.appendingPathComponent(path))
}
