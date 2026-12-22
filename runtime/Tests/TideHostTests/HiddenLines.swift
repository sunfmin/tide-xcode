import Foundation
import SwiftUI
import XCTest

@testable import TideHost

/// A two-line name squeezed so that a filled button hides the foot of its
/// second line, as a windmill's part did in a 2026-12-22 QA trial (iPad at
/// accessibility3), beside names that only touch a button's edge or run
/// under a fill of no control, and a row scrolled under a bar's button:
/// drawn by the Mac canvas as they are, and by the iOS host from `source`.
struct HiddenLines: View {
    private let rust = Color(.sRGB, red: 0.6, green: 0.25, blue: 0.15)

    /// A two-line name given `height` of the 48 points it takes.
    private func name(_ id: String, height: CGFloat) -> some View {
        Text(verbatim: "Kammrad\n3 Daag to laat").font(.system(size: 20)).foregroundStyle(.black).accessibilityIdentifier(id)
            .fixedSize().frame(height: height, alignment: .top)
    }

    private func button(_ id: String) -> some View {
        Button {} label: { Text(verbatim: "Kammen wassen").foregroundStyle(.white).padding(8).background(rust, in: Capsule()) }
            .buttonStyle(.plain).accessibilityIdentifier(id)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 0) { name("hidden", height: 40); button("over") }
            VStack(alignment: .leading, spacing: 0) { name("cut-at-its-feet", height: 43); button("under-its-feet") }
            VStack(alignment: .leading, spacing: 0) { name("touching", height: 45); button("beside") }
            VStack(alignment: .leading, spacing: 0) { name("on-a-card", height: 40); rust.frame(width: 160, height: 30) }
            ScrollView {
                VStack(alignment: .leading, spacing: 0) { ForEach(0..<12, id: \.self) { name("row-\($0)", height: 48) } }
            }
            .frame(width: 200, height: 110)
            .overlay(alignment: .bottomLeading) { button("bar") }
        }
        .background(.white)
    }

    /// This view, as a file of an app declares it.
    static var source: String { get throws { try declared("HiddenLines") } }

    /// Of `elements`, only the names whose second line runs under a button,
    /// by a third or by its letters' feet, are `under` one, named with it,
    /// and none is `covered`.
    static func check(_ elements: [Element], _ host: String, file: StaticString = #filePath, line: UInt = #line) throws {
        for id in ["hidden", "over", "cut-at-its-feet", "under-its-feet", "touching", "beside", "on-a-card", "row-0", "bar"] {
            XCTAssertTrue(elements.contains { $0.id == id }, "\(host): \(id) in \(elements.map(\.id))", file: file, line: line)
        }
        let under = elements.filter { $0.under != nil }
        XCTAssertEqual(under.map(\.id), ["hidden", "cut-at-its-feet"], "\(host): \(under)", file: file, line: line)
        XCTAssertEqual(under.map(\.under), ["over", "under-its-feet"].map { [Overlap(words: "Kammrad 3 Daag to laat", over: "Kammen wassen", element: $0)] }, host, file: file, line: line)
        XCTAssertEqual(elements.filter { $0.covered == true }.map(\.id), [], host, file: file, line: line)
    }
}
