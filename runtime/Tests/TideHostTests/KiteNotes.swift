import SwiftUI
import XCTest

@testable import TideHost

/// Notes in white over a `Canvas` that draws a dark sky and, in some, a pale
/// kite: under a line's last word, in the text's own white there, or clear
/// of the words past a short line's end; and one on a sky that runs from
/// color to color. Drawn by the Mac canvas, and by the iOS host from
/// `source`. A 2026-12-24 QA trial (iPhone Duo unfolded, dark, fa-AF) passed
/// a line whose last word was white on pale paper, read on the sky alone.
struct KiteNotes: View {
    private func color(_ rgb: Int) -> Color {
        Color(.sRGB, red: Double(rgb >> 16 & 0xFF) / 255, green: Double(rgb >> 8 & 0xFF) / 255, blue: Double(rgb & 0xFF) / 255)
    }

    private func sky(to far: Int, kite: CGRect, _ paper: Int) -> some View {
        SwiftUI.Canvas { context, size in
            let run = Gradient(colors: [color(0x30496D), color(far)])
            context.fill(Path(CGRect(origin: .zero, size: size)), with: .linearGradient(run, startPoint: .zero, endPoint: CGPoint(x: 0, y: size.height)))
            context.fill(Path(kite), with: .color(color(paper)))
        }
        .accessibilityHidden(true)
    }

    private func words(_ said: String) -> some View {
        Text(verbatim: said).font(.system(size: 17)).foregroundStyle(.white).fixedSize()
    }

    var body: some View {
        let one = "The black glass held until the end", two = "The black glass held until the end\nof it."
        let under = CGRect(x: 230, y: 0, width: 110, height: 60), past = CGRect(x: 120, y: 32, width: 220, height: 28)
        VStack(spacing: 8) {
            words(one).accessibilityIdentifier("on-kite").frame(width: 340, height: 60, alignment: .leading).background { sky(to: 0x30496D, kite: under, 0x8FB4E4) }
            Button {} label: { words(one).frame(width: 340, height: 60, alignment: .leading) }
                .buttonStyle(.plain).accessibilityIdentifier("button-on-kite").background { sky(to: 0x30496D, kite: under, 0x8FB4E4) }
            words(one).accessibilityIdentifier("lost").frame(width: 340, height: 60, alignment: .leading).background { sky(to: 0x30496D, kite: under, 0xFFFFFF) }
            words(two).accessibilityIdentifier("past-kite").frame(width: 340, height: 60, alignment: .leading).background { sky(to: 0x30496D, kite: past, 0x8FB4E4) }
            words(one).accessibilityIdentifier("sky").frame(width: 340, height: 60, alignment: .leading).background { sky(to: 0x4A6C9C, kite: .zero, 0) }
        }
        .dynamicTypeSize(.large)
    }

    /// This view, as an app's source declares it.
    static var source: String { get throws { try declared("KiteNotes") } }

    /// Asserts that `elements`, a capture of it, read each note on the
    /// ground it shows least on, and none on one its words may be lost in.
    static func check(_ elements: [Element], _ said: String, file: StaticString = #filePath, line: UInt = #line) throws {
        for (id, least) in [("on-kite", 2.1), ("button-on-kite", 2.1), ("lost", nil), ("past-kite", 9.2), ("sky", nil)] as [(String, Double?)] {
            let note = try XCTUnwrap(elements.first { $0.id == id }, "\(said): \(elements)", file: file, line: line)
            guard id != "lost" else {
                XCTAssertNil(note.foreground, "\(said): \(note)", file: file, line: line)
                continue
            }
            func rgb(_ hex: String?) throws -> UInt32 { try XCTUnwrap(hex.flatMap { UInt32($0.dropFirst(), radix: 16) }, "\(said): \(note)", file: file, line: line) }
            let contrast = TideHost.Pixels.contrast(try rgb(note.foreground), try rgb(note.background))
            if let least { XCTAssertEqual(contrast, least, accuracy: 0.3, "\(said): \(note)", file: file, line: line) } else { XCTAssertGreaterThan(contrast, 5, "\(said): \(note)", file: file, line: line) }
        }
    }
}
