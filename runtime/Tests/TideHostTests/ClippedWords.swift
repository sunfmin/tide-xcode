import Foundation
import SwiftUI
import XCTest

@testable import TideHost

/// Words placed beside a mark that run 40 pt past the trailing edge of a
/// `.clipped()` room, alone and in a vertical `ScrollView` `.clipped()`, as
/// Hinaki's river beside an iPad's inspector drew them (a QA trial of
/// 0.1.175, accessibility3), beside the same words whole inside it, a
/// sideways row of pages past its scroll view's edge and rows past a
/// vertical one's foot, which scroll into view: drawn by the Mac canvas as
/// they are, and by the iOS host from `source`.
struct ClippedWords: View {
    /// Its trailing edge `past` points past the room's trailing edge.
    private func words(_ id: String, past: CGFloat) -> some View {
        Text(verbatim: "The black pipe trap").fixedSize().accessibilityIdentifier(id)
            .alignmentGuide(.trailing) { $0[.trailing] - past }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Color.clear.frame(width: 200, height: 30).overlay(alignment: .trailing) { words("cut-room", past: 40) }.clipped()
            Color.clear.frame(width: 200, height: 30).overlay(alignment: .trailing) { words("whole-room", past: -10) }.clipped()
            ScrollView(.vertical) {
                Color.clear.frame(width: 200, height: 300).overlay(alignment: .topTrailing) { words("cut-river", past: 40) }
            }
            .frame(width: 200, height: 80).clipped()
            ScrollView(.horizontal) {
                HStack(spacing: 0) {
                    ForEach(0..<3, id: \.self) { page in
                        Text(verbatim: "Page \(page + 1) of the row").accessibilityIdentifier("page-\(page + 1)").frame(width: 160, alignment: .leading)
                    }
                }
            }
            .frame(width: 200, height: 30)
            ScrollView(.vertical) {
                VStack(alignment: .leading, spacing: 4) {
                    ForEach(0..<6, id: \.self) { row in Text(verbatim: "Row \(row + 1) of the list").accessibilityIdentifier("row-\(row + 1)") }
                }
            }
            .frame(width: 200, height: 50)
        }
        .padding(20)
        .foregroundStyle(.black)
        .background(.white)
    }

    /// This view, as a file of an app declares it.
    static var source: String {
        get throws {
            let file = try String(contentsOfFile: #filePath, encoding: .utf8)
            let start = try XCTUnwrap(file.range(of: "struct ClippedWords")), end = try XCTUnwrap(file.range(of: "    /// This view, as"))
            return "\n" + file[start.lowerBound..<end.lowerBound] + "}\n"
        }
    }

    /// The words past the room's trailing edge are cut there and
    /// `truncated`; none whole inside it, nor a page or a row past a scroll
    /// view's edge, is.
    static func check(_ elements: [Element], _ host: String, file: StaticString = #filePath, line: UInt = #line) throws {
        for id in ["cut-room", "cut-river"] {
            let element = try XCTUnwrap(elements.first { $0.id == id }, "\(host): \(id) in \(elements)", file: file, line: line)
            XCTAssertEqual(element.cut, "right", "\(host): \(element)", file: file, line: line)
            XCTAssertTrue(element.truncated, "\(host): \(element)", file: file, line: line)
        }
        let scrolled = elements.filter { $0.id.hasPrefix("page-") || $0.id.hasPrefix("row-") }
        XCTAssertTrue(scrolled.contains { $0.id == "page-2" }, "\(host): the second page shows in part: \(elements)", file: file, line: line)
        XCTAssertGreaterThan(scrolled.filter { $0.id.hasPrefix("row-") }.count, 1, "\(host): \(elements)", file: file, line: line)
        for element in try [XCTUnwrap(elements.first { $0.id == "whole-room" }, "\(host): \(elements)", file: file, line: line)] + scrolled {
            XCTAssertNil(element.cut, "\(host): \(element)", file: file, line: line)
            XCTAssertFalse(element.truncated, "\(host): \(element)", file: file, line: line)
        }
    }
}
