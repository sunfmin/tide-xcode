import Foundation
import SwiftUI
import XCTest

@testable import TideHost

/// Figures the app makes one element of, each naming itself in its label and
/// carrying its amount in its value, over texts given no value: drawn by the
/// iOS host from `source`.
struct ValuedTexts: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            figure.accessibilityAddTraits(.isStaticText).accessibilityIdentifier("static")
            figure.accessibilityAddTraits(.isHeader).accessibilityIdentifier("header")
            figure.accessibilityAddTraits([.isStaticText, .updatesFrequently]).accessibilityIdentifier("updating")
            Text(verbatim: "Low tide").accessibilityIdentifier("plain")
            Text(verbatim: "66").accessibilityLabel(Text(verbatim: "Boats tonight")).accessibilityIdentifier("labelled")
            Text(verbatim: "Steady breeze").textSelection(.enabled).accessibilityIdentifier("selectable")
        }
        .padding()
    }

    private var figure: some View {
        VStack { Text(verbatim: "140"); Text(verbatim: "cm") }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(verbatim: "Forecast")).accessibilityValue(Text(verbatim: "140 cm"))
    }

    /// This view, as a file of an app declares it.
    static var source: String { get throws { try declared("ValuedTexts") } }

    /// Each figure is a `text` named by its label with the value the app
    /// gave it, whatever its trait; a text given none has none.
    static func check(_ elements: [Element], _ host: String, file: StaticString = #filePath, line: UInt = #line) throws {
        func read(_ ids: [String], _ field: (Element) -> String?) -> [String?] { ids.map { id in elements.first { $0.id == id }.flatMap(field) } }
        let figures = ["static", "header", "updating"], bare = ["plain", "labelled", "selectable"]
        XCTAssertEqual(read(figures + bare, \.role), Array(repeating: "text", count: 6), "\(host): \(elements)", file: file, line: line)
        XCTAssertEqual(read(figures, \.value), ["140 cm", "140 cm", "140 cm"], "\(host): \(elements)", file: file, line: line)
        XCTAssertEqual(read(figures, \.text), ["Forecast", "Forecast", "Forecast"], host, file: file, line: line)
        XCTAssertEqual(read(bare, \.value), [nil, nil, nil], "\(host): \(elements)", file: file, line: line)
    }
}
