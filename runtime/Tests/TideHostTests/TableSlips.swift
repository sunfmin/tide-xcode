import SwiftUI
import XCTest

@testable import TideHost

/// A scroll view whose content has a `Canvas` behind it, side to side and
/// all but its last 30 points tall, over a color the app fills the window
/// with; cards stand on it, and the shadows of the last ones darken that
/// color at its foot. `filled`, the app fills the scroll view with a color of
/// its own over the same drawing, as large as the scroll view. Drawn by the
/// Mac canvas, and by the iOS host from `source`. A 2026-12-24 QA trial
/// (kaset, iPhone, mzn at large) read the shadowed wood as the app's fill.
struct TableSlips: View {
    var filled = false

    private func wood(_ size: CGSize) -> some View {
        SwiftUI.Canvas { context, size in
            context.fill(Path(CGRect(origin: .zero, size: size)), with: .linearGradient(
                Gradient(colors: [Color(.sRGB, red: 0.12, green: 0.11, blue: 0.17), Color(.sRGB, red: 0.36, green: 0.21, blue: 0.13)]),
                startPoint: .zero, endPoint: CGPoint(x: 0, y: size.height)))
        }
        .frame(width: size.width, height: size.height).accessibilityHidden(true)
    }

    private func card(_ words: String) -> some View {
        Text(verbatim: words).frame(maxWidth: .infinity, minHeight: 56)
            .background { RoundedRectangle(cornerRadius: 4).fill(Color(.sRGB, red: 0.9, green: 0.81, blue: 0.62)).shadow(color: .black.opacity(0.4), radius: 12, x: 1, y: 3) }
    }

    var body: some View {
        GeometryReader { room in
            ScrollView {
                VStack(spacing: 8) {
                    Text(verbatim: "Who sells the loom?").foregroundStyle(.white).accessibilityIdentifier("asked").padding(.top, 60)
                    Spacer(minLength: 0)
                    ForEach(0..<3) { _ in HStack(spacing: 8) { card("Snow"); card("Bread") } }
                }
                .padding(.horizontal, 16)
                .frame(minHeight: room.size.height)
                .background(alignment: .top) { if !filled { wood(CGSize(width: room.size.width, height: room.size.height - 30)) } }
            }
            .background { if filled { Color(.sRGB, red: 0x33 / 255, green: 0x66 / 255, blue: 0x99 / 255) } }
            .background { if filled { wood(room.size) } }
        }
        .background { Color(.sRGB, red: 0x3C / 255, green: 0x23 / 255, blue: 0x16 / 255).ignoresSafeArea() }
    }

    /// This view, as an app's source declares it.
    static var source: String { get throws { try declared("TableSlips") } }

    /// Asserts that in `elements`, a capture of it, no container has a
    /// background, or, `filled`, the scroll view's is the app's fill.
    static func check(_ elements: [Element], filled: Bool, _ said: String, file: StaticString = #filePath, line: UInt = #line) throws {
        let planes = elements.filter { $0.role == "container" }
        XCTAssertFalse(planes.isEmpty, "\(said): \(elements)", file: file, line: line)
        guard filled else {
            return XCTAssertEqual(planes.compactMap(\.background), [], "\(said): \(planes)", file: file, line: line)
        }
        // The Mac's canvas draws a color a step off, by its color space.
        let fill = try XCTUnwrap(planes.min { $0.frame[3] < $1.frame[3] }?.background.flatMap { Int($0.dropFirst(), radix: 16) }, "\(said): \(elements)", file: file, line: line)
        for (shift, blue) in [(16, 0x33), (8, 0x66), (0, 0x99)] {
            XCTAssertLessThanOrEqual(abs((fill >> shift & 0xFF) - blue), 2, "\(said): \(planes)", file: file, line: line)
        }
    }
}
