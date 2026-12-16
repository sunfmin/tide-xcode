import Foundation
import SwiftUI
import XCTest

@testable import TideHost

/// A seed tray's cells, each a plain button whose label is its drawing, a
/// soil-filled cell with a seed or a seedling, or an empty rim, beside two
/// `.borderedProminent` actions, one tinted: drawn by the Mac canvas as
/// they are, and by the iOS host from `source`.
struct TrayButtons: View {
    private let soil = Color(.sRGB, red: 0x8A / 255, green: 0x5A / 255, blue: 0x34 / 255)

    private func cell(_ index: Int) -> some View {
        Button {} label: {
            RoundedRectangle(cornerRadius: 6)
                .fill(index % 6 == 5 ? AnyShapeStyle(Color.clear) : AnyShapeStyle(soil))
                .overlay { RoundedRectangle(cornerRadius: 6).strokeBorder(Color(white: 0.6), lineWidth: 1.5) }
                .overlay {
                    switch index % 3 {
                    case 0: Circle().fill(Color(.sRGB, red: 0.95, green: 0.85, blue: 0.5)).frame(width: 8, height: 8)
                    case 1: Image(systemName: "leaf.fill").foregroundStyle(Color(.sRGB, red: 0.3, green: 0.6, blue: 0.2))
                    default: EmptyView()
                    }
                }
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(verbatim: "Cell \(index + 1)")).accessibilityIdentifier("cell-\(index + 1)")
    }

    var body: some View {
        VStack(spacing: 8) {
            Grid(horizontalSpacing: 4, verticalSpacing: 4) {
                ForEach(0..<4) { row in
                    GridRow { ForEach(0..<6) { column in cell(row * 6 + column) } }
                }
            }
            HStack {
                Button {} label: { Text(verbatim: "Sow") }.buttonStyle(.borderedProminent).accessibilityIdentifier("sow")
                Button {} label: { Text(verbatim: "Prick") }.buttonStyle(.borderedProminent).tint(Color(.sRGB, red: 0.2, green: 0.55, blue: 0.25))
                    .accessibilityIdentifier("prick")
            }
        }
    }

    /// This view, as an app's source declares it.
    static var source: String {
        get throws {
            let file = try String(contentsOfFile: #filePath, encoding: .utf8)
            let start = try XCTUnwrap(file.range(of: "struct TrayButtons")), end = try XCTUnwrap(file.range(of: "    /// This view, as"))
            return "\n" + file[start.lowerBound..<end.lowerBound] + "}\n"
        }
    }

    /// Asserts what `elements`, a capture of it on white, say of each button:
    /// the two prominent actions, the cells none.
    static func check(_ elements: [Element], _ said: String, file: StaticString = #filePath, line: UInt = #line) throws {
        XCTAssertEqual(elements.filter { $0.id.hasPrefix("cell-") }.count, 24, "\(said): \(elements)", file: file, line: line)
        XCTAssertEqual(elements.filter(\.prominent).map(\.id), ["sow", "prick"], "\(said): \(elements)", file: file, line: line)
    }
}
