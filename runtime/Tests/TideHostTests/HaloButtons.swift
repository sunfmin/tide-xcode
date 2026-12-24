import SwiftUI
import XCTest

@testable import TideHost

/// Buttons of a drawing over three lines of dark words on a blurred pale
/// ellipse, on a slightly darker ground: drawn by the Mac canvas, and by the
/// iOS host from `source`. On the iPad the drawing's box ends under the
/// first line's letters, above its foot, where the patch alone shows. A
/// 2026-12-24 QA trial (iPad) read some such buttons' words as the patch,
/// 1.01:1.
struct HaloButtons: View {
    private func color(_ rgb: Int) -> Color {
        Color(.sRGB, red: Double(rgb >> 16 & 0xFF) / 255, green: Double(rgb >> 8 & 0xFF) / 255, blue: Double(rgb & 0xFF) / 255)
    }

    private func cake(_ id: String, _ name: String, _ day: String, _ days: String) -> some View {
        Button {} label: {
            VStack(spacing: 5) {
                Color.clear.frame(width: 157, height: 131)
                    .overlay {
                        Canvas { context, size in
                            context.fill(Path(ellipseIn: CGRect(origin: .zero, size: size).insetBy(dx: 40, dy: 12)), with: .color(color(0x9C3A30)))
                        }
                        .frame(width: 209, height: 183).accessibilityHidden(true)
                    }
                VStack(spacing: 1) {
                    Text(verbatim: name).fontWeight(.semibold)
                    Text(verbatim: day)
                    Text(verbatim: days).monospacedDigit().foregroundStyle(color(0x5E4A3C))
                }
                .font(.footnote).foregroundColor(color(0x2B1B12))
                .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
                .background { Ellipse().fill(color(0xFBF5EA)).padding(.horizontal, -14).padding(.vertical, -7).blur(radius: 9) }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain).accessibilityIdentifier(id)
    }

    var body: some View {
        VStack(spacing: 24) {
            cake("turtle", "Red Turtle Kueh", "The Jade Emperor’s Birthday", "in 284 days")
            cake("green", "Green Grass Kueh", "Qingming", "in 334 days")
            cake("peach", "Red Peach Kueh", "Mazu’s Birthday", "in 3 days")
        }
        .padding(24).background(color(0xE3D3B8))
        .environment(\.colorScheme, .light).dynamicTypeSize(.large)
    }

    /// This view, as an app's source declares it.
    static var source: String { get throws { try declared("HaloButtons") } }

    /// Asserts that `elements`, a capture of it, read each button's words in
    /// the color of its faintest line, never in the patch's.
    static func check(_ elements: [Element], _ said: String, file: StaticString = #filePath, line: UInt = #line) throws {
        for id in ["turtle", "green", "peach"] {
            let button = try XCTUnwrap(elements.first { $0.id == id }, "\(said): \(elements)", file: file, line: line)
            func rgb(_ hex: String?) throws -> UInt32 { try XCTUnwrap(hex.flatMap { UInt32($0.dropFirst(), radix: 16) }, "\(said): \(button)", file: file, line: line) }
            let text = try rgb(button.foreground)
            // An iPhone's pixels, 3 to a point, are read at 2, its ink darker.
            XCTAssertEqual(TideHost.Pixels.contrast(text, 0x5E4A3C), 1, accuracy: 0.5, "\(said): \(button)", file: file, line: line)
            XCTAssertGreaterThan(TideHost.Pixels.contrast(text, try rgb(button.background)), 4.5, "\(said): \(button)", file: file, line: line)
        }
    }
}
