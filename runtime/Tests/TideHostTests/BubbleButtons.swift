import Foundation
import SwiftUI
import XCTest

@testable import TideHost

/// A row's buttons each holding a question and, under it, an answer in a
/// speech bubble of a checked token pair (#EFEAE1 light, #3A3631 dark,
/// behind the label's color), as a fill and as a `Canvas`: drawn by the
/// Mac canvas as they are, and by the iOS host from `source`. A 2026-12-18
/// QA trial saw the bubble read as the button's words.
struct BubbleButtons: View {
    @Environment(\.colorScheme) private var scheme

    private var bubble: Color {
        scheme == .dark ? Color(.sRGB, red: 0x3A / 255, green: 0x36 / 255, blue: 0x31 / 255) : Color(.sRGB, red: 0xEF / 255, green: 0xEA / 255, blue: 0xE1 / 255)
    }

    private var shape: UnevenRoundedRectangle {
        UnevenRoundedRectangle(topLeadingRadius: 4, bottomLeadingRadius: 16, bottomTrailingRadius: 16, topTrailingRadius: 16)
    }

    private func row(_ id: String, canvas: Bool) -> some View {
        Button {} label: {
            VStack(alignment: .leading, spacing: 4) {
                Text(verbatim: "What did you cook on Sundays?").font(.system(size: 40, weight: .semibold))
                if canvas {
                    answer.background {
                        Canvas { context, size in
                            context.fill(shape.path(in: CGRect(origin: .zero, size: size)), with: .color(bubble))
                        }
                        .accessibilityHidden(true)
                    }
                } else {
                    answer.background(bubble, in: shape)
                }
                Text(verbatim: "Sunday lunch, March").font(.system(size: 32)).foregroundStyle(Color(white: 0.4))
            }
            .frame(width: 340, alignment: .leading).contentShape(Rectangle())
        }
        .buttonStyle(.plain).accessibilityIdentifier(id)
    }

    private var answer: some View {
        Text(verbatim: "Pašticada, but only at Christmas.").font(.system(size: 40)).lineLimit(2)
            .padding(.horizontal, 12).padding(.vertical, 8)
    }

    var body: some View {
        VStack(spacing: 16) {
            row("filled", canvas: false)
            row("canvas", canvas: true)
        }
    }

    /// This view, as an app's source declares it.
    static var source: String {
        get throws {
            let file = try String(contentsOfFile: #filePath, encoding: .utf8)
            let start = try XCTUnwrap(file.range(of: "struct BubbleButtons")), end = try XCTUnwrap(file.range(of: "    /// This view, as"))
            return "\n" + file[start.lowerBound..<end.lowerBound] + "}\n"
        }
    }

    /// Asserts what `elements`, a capture of it, say of each button: its
    /// words read, the faintest its grey caption (4.4:1 to 7.3:1), never the
    /// bubble's fill against the row (1.2:1 light, 1.4:1 dark).
    static func check(_ elements: [Element], _ said: String, file: StaticString = #filePath, line: UInt = #line) throws {
        func rgb(_ hex: String?) -> UInt32? { hex.flatMap { UInt32($0.dropFirst(), radix: 16) } }
        for id in ["filled", "canvas"] {
            let button = try XCTUnwrap(elements.first { $0.id == id }, "\(said): \(id) of \(elements)", file: file, line: line)
            let (text, on) = (try XCTUnwrap(rgb(button.foreground), "\(said): \(button)", file: file, line: line), try XCTUnwrap(rgb(button.background), "\(said): \(button)", file: file, line: line))
            let read = TideHost.Pixels.contrast(text, on)
            XCTAssertGreaterThan(read, 3, "\(said): \(id) read at \(read): \(button)", file: file, line: line)
        }
    }
}
