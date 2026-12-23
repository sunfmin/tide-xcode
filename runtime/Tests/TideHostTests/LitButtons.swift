import SwiftUI
import XCTest

@testable import TideHost

/// Rows of two lines, the second short, each a button over a light that
/// falls aslant from one color to a near one, from another place in each:
/// cream words over dark brown, dark ones over cream, and brown ones too
/// faint on the first. Drawn by the Mac canvas, and by the iOS host from
/// `source`. In one row of the first two the light alone, beside the short
/// line, passes for a run of words. A 2026-12-24 QA trial (iPad, dark) read such a row's cream words
/// as the light beside its short line, 1.28:1.
struct LitButtons: View {
    private func color(_ rgb: Int) -> Color {
        Color(.sRGB, red: Double(rgb >> 16 & 0xFF) / 255, green: Double(rgb >> 8 & 0xFF) / 255, blue: Double(rgb & 0xFF) / 255)
    }

    private func rows(_ id: String, _ words: Int, on far: Int, to near: Int, from first: Double = 0) -> some View {
        ForEach(0..<4) { row in
            let start = first + Double(row) * 0.25
            Button {} label: {
                Text(verbatim: "Look at my hands, not at him. I hold\nthe reins.").font(.system(size: 17)).foregroundStyle(color(words))
                    .fixedSize().frame(width: 340, height: 50, alignment: .leading)
            }
            .buttonStyle(.plain).accessibilityIdentifier("\(id)-\(row)")
            .background {
                LinearGradient(colors: [color(far), color(near)], startPoint: UnitPoint(x: start, y: 0), endPoint: UnitPoint(x: start + 0.15, y: 2))
            }
        }
    }

    var body: some View {
        VStack(spacing: 4) {
            rows("cream", 0xFFEFCF, on: 0x5A3413, to: 0x905826)
            rows("dark", 0x2A170A, on: 0xE6C584, to: 0xFFF4D2, from: 0.1)
            rows("faint", 0x6F431B, on: 0x5A3413, to: 0x905826)
        }
        .dynamicTypeSize(.large)
    }

    /// This view, as an app's source declares it.
    static var source: String { get throws { try declared("LitButtons") } }

    /// Asserts that `elements`, a capture of it, read each row's words as
    /// they are drawn, the faint ones as faint, and never as the light.
    static func check(_ elements: [Element], _ said: String, file: StaticString = #filePath, line: UInt = #line) throws {
        for (id, words, legible) in [("cream", UInt32(0xFFEFCF), true), ("dark", 0x2A170A, true), ("faint", 0x6F431B, false)] {
            for row in 0..<4 {
                let button = try XCTUnwrap(elements.first { $0.id == "\(id)-\(row)" }, "\(said): \(elements)", file: file, line: line)
                func rgb(_ hex: String?) throws -> UInt32 { try XCTUnwrap(hex.flatMap { UInt32($0.dropFirst(), radix: 16) }, "\(said): \(button)", file: file, line: line) }
                let text = try rgb(button.foreground), contrast = TideHost.Pixels.contrast(text, try rgb(button.background))
                XCTAssertEqual(TideHost.Pixels.contrast(text, words), 1, accuracy: 0.2, "\(said): \(button)", file: file, line: line)
                XCTAssertTrue(legible ? contrast > 4.5 : contrast < 3, "\(said): \(contrast) of \(button)", file: file, line: line)
            }
        }
    }
}
