import Foundation
import SwiftUI
import XCTest

@testable import TideHost

/// A seed tray's cells, each a plain button whose label is its drawing, a
/// soil-filled cell with a seed or a seedling, or an empty rim, and a
/// season's jars, each a borderless button whose label is a shape of its
/// own filled with the accent to its share of the litres, beside two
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

    /// A jar's outline, a path of its own, as no stock shape is.
    private struct Jar: Shape {
        func path(in r: CGRect) -> Path {
            var path = Path()
            path.move(to: CGPoint(x: r.minX + r.width * 0.3, y: r.minY))
            path.addLine(to: CGPoint(x: r.minX + r.width * 0.7, y: r.minY))
            path.addQuadCurve(to: CGPoint(x: r.minX + r.width * 0.65, y: r.maxY), control: CGPoint(x: r.maxX + r.width * 0.2, y: r.midY))
            path.addLine(to: CGPoint(x: r.minX + r.width * 0.35, y: r.maxY))
            path.addQuadCurve(to: CGPoint(x: r.minX + r.width * 0.3, y: r.minY), control: CGPoint(x: r.minX - r.width * 0.2, y: r.midY))
            path.closeSubpath()
            return path
        }
    }

    /// A jar filled to `level`, as a log's chart draws its marks (Vaji, a
    /// 2026-12-19 QA trial: the fullest read prominent).
    private func jar(_ index: Int, level: CGFloat) -> some View {
        Button {} label: {
            ZStack {
                Jar().fill(Color.accentColor)
                    .mask(alignment: .bottom) {
                        GeometryReader { g in
                            Rectangle().frame(height: g.size.height * level).frame(maxHeight: .infinity, alignment: .bottom)
                        }
                    }
                Jar().stroke(Color(white: 0.5), lineWidth: 1.5)
            }
            .frame(width: 44, height: 60)
            .contentShape(Rectangle())
        }
        .buttonStyle(.borderless)
        .accessibilityLabel(Text(verbatim: "Jar \(index + 1)")).accessibilityIdentifier("jar-\(index + 1)")
    }

    var body: some View {
        VStack(spacing: 8) {
            HStack(spacing: 4) {
                ForEach(0..<4) { index in jar(index, level: [1, 0.75, 0.5, 0.2][index]) }
            }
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
    /// the two prominent actions, the cells and the jars none.
    static func check(_ elements: [Element], _ said: String, file: StaticString = #filePath, line: UInt = #line) throws {
        XCTAssertEqual(elements.filter { $0.id.hasPrefix("cell-") }.count, 24, "\(said): \(elements)", file: file, line: line)
        XCTAssertEqual(elements.filter { $0.id.hasPrefix("jar-") }.count, 4, "\(said): \(elements)", file: file, line: line)
        XCTAssertEqual(elements.filter(\.prominent).map(\.id), ["sow", "prick"], "\(said): \(elements)", file: file, line: line)
    }
}
