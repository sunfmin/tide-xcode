import Foundation
import SwiftUI
import XCTest

@testable import TideHost

/// Buttons that are pictures, beside those that are not: drawn by the Mac
/// canvas as they are, and by the iOS host from `source`.
struct PictureButtons: View {
    /// Two cloths of a quilt, 1.94:1, the second
    /// in a flying goose, as wide for its height as words are.
    private var cloth: some View {
        SwiftUI.Canvas { context, size in
            context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(Color(.sRGB, red: 0.87, green: 0.73, blue: 0.41)))
            let goose = Path { $0.addLines([CGPoint(x: 8, y: 28), CGPoint(x: 26, y: 12), CGPoint(x: 44, y: 28)]) }
            context.fill(goose, with: .color(Color(.sRGB, red: 0.44, green: 0.56, blue: 0.45)))
        }
    }

    var body: some View {
        VStack(spacing: 8) {
            HStack(spacing: 8) {
                Button {} label: { cloth.frame(width: 72, height: 72) }
                    .accessibilityLabel(Text(verbatim: "Churn Dash")).accessibilityIdentifier("block")
                Button {} label: { cloth.frame(width: 50, height: 50) }
                    .accessibilityLabel(Text(verbatim: "Pinwheel")).accessibilityIdentifier("small-block")
                Button {} label: {
                    VStack(spacing: 4) {
                        cloth.frame(width: 72, height: 50)
                        Text(verbatim: "Ohio Star").font(.system(size: 13)).foregroundStyle(Color(white: 0.8))
                    }
                }
                .accessibilityIdentifier("captioned")
            }
            .buttonStyle(.plain)
            HStack(spacing: 8) {
                Button {} label: { Text(verbatim: "Sew") }.accessibilityIdentifier("sew")
                Button {} label: { Text(verbatim: "Sew").frame(width: 100, height: 80) }.accessibilityIdentifier("sew-large")
                Button {} label: { Image(systemName: "plus") }.accessibilityLabel(Text(verbatim: "Add")).accessibilityIdentifier("add")
            }
            .buttonStyle(.borderedProminent)
            // The parts of one saturated drawing, each a transparent
            // button, and a filled button over the same drawing.
            ZStack {
                SwiftUI.Canvas { context, size in
                    context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(Color(.sRGB, red: 0.95, green: 0.45, blue: 0.1)))
                    context.fill(Path(ellipseIn: CGRect(x: 0, y: 0, width: size.height, height: size.height)), with: .color(Color(.sRGB, red: 0.2, green: 0.3, blue: 0.85)))
                }
                HStack(spacing: 8) {
                    ForEach(0..<3) { part in
                        Button {} label: { Color.clear.frame(width: 64, height: 64).contentShape(Circle()) }
                            .buttonStyle(.plain)
                            .accessibilityLabel(Text(verbatim: "Part \(part + 1)")).accessibilityIdentifier("part-\(part + 1)")
                    }
                    Button {} label: { Text(verbatim: "Sew") }.buttonStyle(.borderedProminent).accessibilityIdentifier("sew-on-cloth")
                }
            }
            .frame(width: 330, height: 80)
        }
    }

    /// This view, as an app's source declares it.
    static var source: String {
        get throws {
            let file = try String(contentsOfFile: #filePath, encoding: .utf8)
            let start = try XCTUnwrap(file.range(of: "struct PictureButtons")), end = try XCTUnwrap(file.range(of: "    /// This view, as"))
            return "\n" + file[start.lowerBound..<end.lowerBound] + "}\n"
        }
    }

    /// Asserts what `elements`, a capture of it on white, say of each button.
    static func check(_ elements: [Element], _ said: String, file: StaticString = #filePath, line: UInt = #line) throws {
        func one(_ id: String) throws -> Element { try XCTUnwrap(elements.first { $0.id == id }, "\(said): \(id) of \(elements)", file: file, line: line) }
        for id in ["block", "small-block"] {
            let block = try one(id)
            XCTAssertNil(block.foreground, "\(said): \(block)", file: file, line: line)
            XCTAssertFalse(block.prominent, "\(said): \(block)", file: file, line: line)
        }
        let captioned = try one("captioned")
        XCTAssertFalse(captioned.prominent, "\(said): \(captioned)", file: file, line: line)
        func rgb(_ hex: String?) throws -> UInt32 { try XCTUnwrap(UInt32(XCTUnwrap(hex, "\(said): \(captioned)", file: file, line: line).dropFirst(), radix: 16)) }
        XCTAssertEqual(TideHost.Pixels.contrast(try rgb(captioned.foreground), try rgb(captioned.background)), 1.6, accuracy: 0.15, "\(said): \(captioned)", file: file, line: line)
        // A transparent part of one drawing shows the drawing's colors,
        // none of its own fill.
        for id in ["part-1", "part-2", "part-3"] {
            let part = try one(id)
            XCTAssertFalse(part.prominent, "\(said): \(part)", file: file, line: line)
        }
        for id in ["sew", "sew-large", "add", "sew-on-cloth"] {
            let button = try one(id)
            XCTAssertTrue(button.prominent, "\(said): \(button)", file: file, line: line)
        }
    }
}
