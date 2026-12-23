import SwiftUI
import XCTest

@testable import TideHost

/// Buttons whose words, cream or a color of the ground's own, stand on a
/// `Canvas` that runs from one dark color to another: drawn by the Mac
/// canvas, and by the iOS host from `source`. A 2026-12-23 QA trial (Ibala,
/// iPhone Duo unfolded, dark) read cream words of three lines at 1.30:1, a
/// band of the sky as their ink.
struct GradientButtons: View {
    private func name(_ id: String, _ words: String, _ color: Color, height: CGFloat) -> some View {
        Button {} label: {
            Text(verbatim: words).font(.system(size: 20, weight: .semibold)).foregroundStyle(color)
                .multilineTextAlignment(.leading).padding(.horizontal, 16).frame(width: 290, height: height, alignment: .leading)
        }
        .buttonStyle(.plain).accessibilityIdentifier(id)
        .background {
            SwiftUI.Canvas { context, size in
                let sky = Gradient(colors: [Color(.sRGB, red: 0x2F / 255, green: 0x2A / 255, blue: 0x3A / 255), Color(.sRGB, red: 0x5B / 255, green: 0x4A / 255, blue: 0x4C / 255)])
                context.fill(Path(CGRect(origin: .zero, size: size)), with: .linearGradient(sky, startPoint: .zero, endPoint: CGPoint(x: 0, y: size.height)))
            }
            .accessibilityHidden(true)
        }
    }

    var body: some View {
        let cream = Color(.sRGB, red: 0xF7 / 255, green: 0xEF / 255, blue: 0xE1 / 255), dusk = Color(.sRGB, red: 0x48 / 255, green: 0x3A / 255, blue: 0x43 / 255)
        let three = "Inkomo Enamabala\nNjengezintaba ZaseNgome\nEkuseni"
        VStack(spacing: 8) {
            name("cream-steep", three, cream, height: 80)
            name("cream", three, cream, height: 157)
            name("dusk", three, dusk, height: 157)
            name("one-line", "Inkomo Enamabala", cream, height: 157)
        }
    }

    /// This view, as an app's source declares it.
    static var source: String { get throws { try declared("GradientButtons") } }

    /// Asserts that `elements`, a capture of it, read the cream words as
    /// cream and those of the ground's color as too faint.
    static func check(_ elements: [Element], _ said: String, file: StaticString = #filePath, line: UInt = #line) throws {
        for (id, legible) in [("cream-steep", true), ("cream", true), ("dusk", false), ("one-line", true)] {
            let button = try XCTUnwrap(elements.first { $0.id == id }, "\(said): \(elements)", file: file, line: line)
            func rgb(_ hex: String?) throws -> UInt32 { try XCTUnwrap(UInt32(XCTUnwrap(hex, "\(said): \(button)", file: file, line: line).dropFirst(), radix: 16)) }
            let text = try rgb(button.foreground), contrast = TideHost.Pixels.contrast(text, try rgb(button.background))
            XCTAssertEqual(TideHost.Pixels.contrast(text, legible ? 0xF7EFE1 : 0x483A43), 1, accuracy: legible ? 0.15 : 0.3, "\(said): \(button)", file: file, line: line)
            if legible { XCTAssertGreaterThan(contrast, 7, "\(said): \(button)", file: file, line: line) } else { XCTAssertLessThan(contrast, 1.5, "\(said): \(button)", file: file, line: line) }
        }
    }
}
