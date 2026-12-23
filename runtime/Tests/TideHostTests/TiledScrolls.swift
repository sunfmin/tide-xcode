import SwiftUI
import XCTest

@testable import TideHost

/// Two scroll views over one hidden `Canvas` of tiles, larger than both and
/// behind them: one the app fills with nothing and one it fills with a
/// color; drawn by the Mac canvas, and by the iOS host from `source`. A
/// 2026-12-23 QA trial (Ummira, iPhone Duo unfolded at accessibility3) read
/// the commonest tile's shade as the first's fill.
struct TiledScrolls: View {
    private func words(_ id: String) -> some View {
        ScrollView { Text(verbatim: "Noon").foregroundStyle(.white).accessibilityIdentifier(id).padding(20).frame(maxWidth: .infinity, alignment: .leading) }
    }

    var body: some View {
        VStack(spacing: 20) {
            words("bare")
            words("filled").background(Color(.sRGB, red: 0x33 / 255, green: 0x66 / 255, blue: 0x99 / 255))
        }
        .padding(.vertical, 40)
        .background {
            SwiftUI.Canvas { context, size in
                for row in 0...Int(size.height / 80) {
                    for column in 0...Int(size.width / 80) {
                        let shade = (row + column) % 3 == 0 ? 0xA3 : 0x9E
                        context.fill(Path(CGRect(x: column * 80, y: row * 80, width: 80, height: 80)),
                                     with: .color(Color(.sRGB, red: Double(shade) / 255, green: 0x46 / 255, blue: 0x2A / 255)))
                    }
                }
            }
            .accessibilityHidden(true).ignoresSafeArea()
        }
    }

    /// This view, as an app's source declares it.
    static var source: String { get throws { try declared("TiledScrolls") } }

    /// Asserts that of `elements`, a capture of it, the scroll view the app
    /// fills has that fill as its background, and the other none.
    static func check(_ elements: [Element], _ said: String, file: StaticString = #filePath, line: UInt = #line) throws {
        func background(_ id: String) throws -> String? {
            let words = try XCTUnwrap(elements.first { $0.id == id }, "\(said): \(elements)", file: file, line: line).frame
            let around = elements.filter { $0.role == "container" && $0.frame[1] <= words[1] && $0.frame[1] + $0.frame[3] >= words[1] + words[3] }
            let scroll = try XCTUnwrap(around.min { $0.frame[3] < $1.frame[3] }, "\(said): \(elements)", file: file, line: line)
            XCTAssertGreaterThan(scroll.frame[1], 0, "\(said): a scroll view's, not the window's: \(scroll)", file: file, line: line)
            return scroll.background
        }
        XCTAssertNil(try background("bare"), said, file: file, line: line)
        // The Mac's canvas draws a color a step off, by its color space.
        let fill = try XCTUnwrap(background("filled").flatMap { Int($0.dropFirst(), radix: 16) }, "\(said): \(elements)", file: file, line: line)
        for (shift, blue) in [(16, 0x33), (8, 0x66), (0, 0x99)] {
            XCTAssertLessThanOrEqual(abs((fill >> shift & 0xFF) - blue), 2, "\(said): \(elements)", file: file, line: line)
        }
    }
}
