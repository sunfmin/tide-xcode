import Foundation
import SwiftUI
import TideScene
import XCTest

@testable import TideHost

/// Words in Nastaliq, whose joined glyphs have no character of their own to
/// be read back by: a line whole in its frame, the same line in one 20 pt
/// too narrow, and texts drawn over each other, each an element of its own
/// and joined in one (chambers of a kiln, a QA trial of 0.1.227): drawn by
/// the Mac canvas as they are, and by the iOS host from `source`.
struct NastaliqWords: View {
    private static let line = "خانہ ۵، کل ۱۴، ۲۶٬۰۰۰ اٹاں"

    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            Text(verbatim: Self.line).lineLimit(1).accessibilityIdentifier("whole").padding(.bottom, 50)
                .overlay(alignment: .bottomLeading) {
                    Text(verbatim: Self.line).lineLimit(1).accessibilityIdentifier("narrow").padding(.trailing, 20)
                }
            ZStack {
                Text(verbatim: "سڑک والا پاسا").accessibilityIdentifier("road").position(x: 80, y: 30)
                Text(verbatim: "مسیت والا").accessibilityIdentifier("mosque").position(x: 100, y: 36)
            }
            .frame(width: 200, height: 70)
            ZStack {
                Text(verbatim: "سڑک والا پاسا").position(x: 80, y: 30)
                Text(verbatim: "مسیت والا").position(x: 100, y: 36)
            }
            .frame(width: 200, height: 70)
            .accessibilityElement(children: .combine).accessibilityIdentifier("chamber")
        }
        .padding(20)
        .foregroundStyle(.black)
        .background(.white)
        .typesetInItsLocale()
    }

    /// This view, as a file of an app declares it.
    static var source: String { get throws { try declared("NastaliqWords") } }

    /// The narrow line alone is `truncated`, and each overlap quotes both
    /// texts as the app wrote them.
    static func check(_ elements: [Element], _ host: String, file: StaticString = #filePath, line: UInt = #line) throws {
        func element(_ id: String) throws -> Element {
            try XCTUnwrap(elements.first { $0.id == id }, "\(host): \(id) in \(elements)", file: file, line: line)
        }
        XCTAssertEqual(try ["whole", "narrow"].map { try element($0).truncated }, [false, true], "\(host): \(elements)", file: file, line: line)
        for (id, over) in [("road", "mosque"), ("chamber", "chamber")] {
            XCTAssertEqual(try element(id).overlaps, [Overlap(words: "سڑک والا پاسا", over: "مسیت والا", element: over)], "\(host): \(id)", file: file, line: line)
        }
    }
}
