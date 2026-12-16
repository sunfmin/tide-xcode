import Foundation
import SwiftUI
import XCTest

@testable import TideHost

/// Buttons of words, with and without a drawing made of shapes: drawn by
/// the Mac canvas as they are, and by the iOS host from `source`.
struct ShapeButtons: View {
    private func grey(_ level: Int) -> Color { Color(.sRGB, red: Double(level) / 255, green: Double(level) / 255, blue: Double(level) / 255) }

    /// A dish's stages, in the same grey whether solid or an outline.
    private func bar(_ height: CGFloat) -> some View {
        HStack(spacing: 1) {
            RoundedRectangle(cornerRadius: 3).fill(grey(155)).frame(width: 40)
            RoundedRectangle(cornerRadius: 3).fill(grey(155)).frame(width: 50)
            RoundedRectangle(cornerRadius: 3).strokeBorder(grey(155), lineWidth: 1.5)
        }
        .frame(height: height)
    }

    private func dish(_ id: String, _ level: Int, bar height: CGFloat) -> some View {
        Button {} label: {
            VStack(alignment: .leading, spacing: 4) {
                Text(verbatim: "Smoked fish, cold").font(.system(size: 13)).foregroundStyle(grey(level))
                bar(height)
            }
            .padding(.vertical, 4).frame(width: 300).contentShape(Rectangle())
        }
        .buttonStyle(.plain).accessibilityIdentifier(id)
    }

    private func filled(_ id: String, _ level: Int) -> some View {
        Button {} label: {
            Text(verbatim: "Serve the dinner").font(.system(size: 13)).foregroundStyle(grey(level))
                .padding(8).background(RoundedRectangle(cornerRadius: 8).fill(grey(90)))
        }
        .buttonStyle(.plain).accessibilityIdentifier(id)
    }

    var body: some View {
        VStack(spacing: 8) {
            dish("thin-bar", 92, bar: 5)
            dish("bar", 92, bar: 14)
            dish("thick-bar", 92, bar: 40)
            dish("faint-over-bar", 190, bar: 14)
            Button {} label: {
                VStack {
                    Text(verbatim: "Smoked fish, cold").font(.system(size: 13)).foregroundStyle(grey(92))
                    HStack {
                        Path { $0.addLines([CGPoint(x: 0, y: 14), CGPoint(x: 20, y: 0), CGPoint(x: 40, y: 14)]) }.fill(grey(155)).frame(width: 41, height: 14)
                        RoundedRectangle(cornerRadius: 3).strokeBorder(grey(155), style: StrokeStyle(lineWidth: 1.5, dash: [4, 3])).frame(width: 42, height: 14)
                        Capsule().fill(LinearGradient(colors: [grey(155), grey(140)], startPoint: .leading, endPoint: .trailing)).frame(width: 43, height: 14)
                        Capsule().fill(grey(155)).shadow(radius: 2).frame(width: 44, height: 14)
                        Path { $0.move(to: .zero); $0.addLine(to: CGPoint(x: 40, y: 14)) }.stroke(grey(155), lineWidth: 2).frame(width: 45, height: 14)
                        Divider().frame(width: 46, height: 14)
                        Circle().trim(from: 0, to: 0.6).stroke(grey(155), lineWidth: 2).frame(width: 14, height: 14)
                    }
                }
            }
            .buttonStyle(.plain).accessibilityIdentifier("drawing")
            Button {} label: { Text(verbatim: "Smoked fish, cold").font(.system(size: 13)).foregroundStyle(grey(155)) }
                .buttonStyle(.plain).accessibilityIdentifier("faint")
            filled("filled", 255)
            filled("faint-filled", 150)
        }
    }

    /// This view, as an app's source declares it.
    static var source: String {
        get throws {
            let file = try String(contentsOfFile: #filePath, encoding: .utf8)
            let start = try XCTUnwrap(file.range(of: "struct ShapeButtons")), end = try XCTUnwrap(file.range(of: "    /// This view, as"))
            return "\n" + file[start.lowerBound..<end.lowerBound] + "}\n"
        }
    }

    /// Asserts what `elements`, a capture of it on white, say of each button.
    static func check(_ elements: [Element], _ said: String, file: StaticString = #filePath, line: UInt = #line) throws {
        func rgb(_ hex: String?) -> UInt32? { hex.flatMap { UInt32($0.dropFirst(), radix: 16) } }
        for (id, drawn) in [("thin-bar", 6.8), ("bar", 6.8), ("thick-bar", 6.8), ("drawing", 6.8), ("faint-over-bar", 1.85), ("faint", 2.8), ("filled", 6.9), ("faint-filled", 2.3)] {
            let button = try XCTUnwrap(elements.first { $0.id == id }, "\(said): \(id) of \(elements)", file: file, line: line)
            let (text, on) = (try XCTUnwrap(rgb(button.foreground), "\(said): \(button)", file: file, line: line), try XCTUnwrap(rgb(button.background), "\(said): \(button)", file: file, line: line))
            // Smoothing has small text read fainter on the Mac, and darker
            // on iOS, by where its pixels fall (#5C5C5C as #464646 to
            // #4B4B4B): never as far as the bar's 2.8, nor across 4.5.
            let read = TideHost.Pixels.contrast(text, on)
            XCTAssertTrue((drawn * 0.85...drawn * 1.5).contains(read), "\(said): \(read) for \(drawn): \(button)", file: file, line: line)
        }
    }
}
