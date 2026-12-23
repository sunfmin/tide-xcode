import SwiftUI
import XCTest

@testable import TideHost

/// A `.borderedProminent` button near the foot of a scrolled column, over a
/// drawing wider than itself most of which it covers: drawn by the Mac
/// canvas, and by the iOS host from `source`. A 2026-12-23 QA trial (Sabat,
/// iPhone at accessibility3) read neither its fill nor its words.
struct BasketButtons: View {
    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                ForEach(0..<9) { Text(verbatim: "Line \($0)").font(.title) }
                Button {} label: {
                    Text(verbatim: "Let the Basket Down").font(.title2.weight(.semibold)).foregroundStyle(.white)
                        .multilineTextAlignment(.center).frame(maxWidth: .infinity, minHeight: 100)
                }
                .buttonStyle(.borderedProminent).buttonBorderShape(.roundedRectangle(radius: 8))
                .tint(Color(.sRGB, red: 0x12 / 255, green: 0x59 / 255, blue: 0x9A / 255))
                .accessibilityIdentifier("let-down")
                .padding(.horizontal, 24).padding(.top, 20).padding(.bottom, 32)
                .background {
                    SwiftUI.Canvas { context, size in
                        context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(Color(.sRGB, red: 0.68, green: 0.53, blue: 0.32)))
                    }
                    .accessibilityHidden(true)
                }
            }
            .padding(.horizontal, 8).padding(.bottom, 8)
        }
        .defaultScrollAnchor(.bottom)
    }

    /// This view, as an app's source declares it.
    static var source: String { get throws { try declared("BasketButtons") } }

    /// Asserts that `elements`, a capture of it, read the button's fill, its
    /// tint, and its words on it.
    static func check(_ elements: [Element], _ said: String, file: StaticString = #filePath, line: UInt = #line) throws {
        let button = try XCTUnwrap(elements.first { $0.id == "let-down" }, "\(said): \(elements)", file: file, line: line)
        XCTAssertTrue(button.prominent, "\(said): \(button)", file: file, line: line)
        XCTAssertEqual(button.foreground, "#FFFFFF", "\(said): \(button)", file: file, line: line)
        // The Mac's canvas draws a color a step off, by its color space.
        let fill = try XCTUnwrap(button.background.flatMap { Int($0.dropFirst(), radix: 16) }, "\(said): \(button)", file: file, line: line)
        for (shift, tint) in [(16, 0x12), (8, 0x59), (0, 0x9A)] {
            XCTAssertLessThanOrEqual(abs((fill >> shift & 0xFF) - tint), 2, "\(said): \(button)", file: file, line: line)
        }
    }
}
