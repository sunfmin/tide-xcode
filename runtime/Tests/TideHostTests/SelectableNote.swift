import Foundation
import SwiftUI
import XCTest

@testable import TideHost

/// A note drawn as the starter's opened item draws it, selectable, beside a
/// bar that says how far it is: drawn by the iOS host from `source`.
struct SelectableNote: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(verbatim: "Cool mornings and steady breeze. Sail to the far atolls.")
                .textSelection(.enabled).accessibilityIdentifier("note")
            ProgressView(value: 1, total: 4) { Text(verbatim: "Copying") }.accessibilityIdentifier("bar")
        }
        .padding()
    }

    /// This view, as a file of an app declares it.
    static var source: String { get throws { try declared("SelectableNote") } }

    /// The note is one `text`, read with its words, and the bar alone is a
    /// `progress`: the element selection adds is the text's.
    static func check(_ elements: [Element], _ host: String, file: StaticString = #filePath, line: UInt = #line) throws {
        let note = "Cool mornings and steady breeze. Sail to the far atolls."
        XCTAssertEqual(elements.filter { $0.text == note || $0.value == note }.map(\.role), ["text"], "\(host): \(elements)", file: file, line: line)
        XCTAssertEqual(elements.filter { $0.role == "progress" }.map(\.id), ["bar"], "\(host): \(elements)", file: file, line: line)
    }
}
