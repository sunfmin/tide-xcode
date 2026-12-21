import Foundation
import XCTest

/// The view `name` of the test file `path` as a file of an app declares it:
/// its struct up to the line `/// This view, as`, closed, which the iOS host
/// builds from source.
func declared(_ name: String, in path: String = #filePath) throws -> String {
    let file = try String(contentsOfFile: path, encoding: .utf8)
    let start = try XCTUnwrap(file.range(of: "struct \(name)")), end = try XCTUnwrap(file.range(of: "    /// This view, as"))
    return "\n" + file[start.lowerBound..<end.lowerBound] + "}\n"
}
