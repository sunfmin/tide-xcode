import Foundation
import SwiftUI
import XCTest

@testable import TideHost

/// A sideways row of 48 pt buttons that runs on past its room, as Khipu's
/// evenings beside an iPhone Duo's inspector (a QA trial of 0.1.186): two
/// whole in the room, one of them faint, one 14 pt into it, its words all
/// but outside, and one wholly past it, `.clipped()` at the room's edge or
/// not: drawn by the Mac canvas in a scroll view `past` points wider than
/// its room, and by the iOS host, from `source`, in one that runs under an
/// inspector's glass by itself.
struct CutCords: View {
    var clipped = true
    var past: CGFloat = 0

    private func cord(_ id: String, _ color: Color = .black) -> some View {
        // Led by a blank as wide as a digit: 14 pt into the room, no glyph is.
        Button {} label: { Text(verbatim: "\u{2007}128").font(.system(size: 13).monospacedDigit()).foregroundStyle(color).frame(width: 48, height: 60) }
            .buttonStyle(.plain).accessibilityIdentifier(id)
    }

    private func row(_ room: CGFloat) -> some View {
        ScrollView(.horizontal) {
            HStack(spacing: 4) {
                cord("whole-cord")
                cord("faint-cord", Color(.sRGB, red: 0.965, green: 0.965, blue: 0.965))
                Color.clear.frame(width: room - 14 - 108, height: 1)
                cord("cut-cord")
                // Grey, so the glass blurs it to what reads as faint words.
                cord("past-cord", Color(.sRGB, white: 0.6))
                Color.clear.frame(width: 600, height: 1)
            }
        }
        .frame(width: room + past, height: 80)
        .frame(width: room, alignment: .leading)
    }

    var body: some View {
        GeometryReader { room in
            if clipped { row(room.size.width).clipped() } else { row(room.size.width) }
        }
        // A ground of two whites a step apart, as Khipu's was under its
        // cords: where no glyph shows, that step read as the words' ink. In
        // stripes, so it crosses them however tall the window's bar is.
        .background {
            VStack(spacing: 0) {
                ForEach(0..<100, id: \.self) { stripe in
                    Color(.sRGB, white: stripe % 3 == 0 ? 0.992 : 1).frame(height: 4)
                }
            }
            .frame(maxHeight: .infinity, alignment: .top)
            .ignoresSafeArea(edges: .horizontal)
        }
    }

    /// This view, as a file of an app declares it.
    static var source: String { get throws { try declared("CutCords") } }

    /// The cord cut in its words has no color to judge, nor has the one past
    /// the room where it is an element; those whole in it are read as they
    /// are drawn, the faint one under 1.12:1.
    static func check(_ elements: [Element], _ host: String, file: StaticString = #filePath, line: UInt = #line) throws {
        func cord(_ id: String) throws -> Element { try XCTUnwrap(elements.first { $0.id == id }, "\(host): \(id) in \(elements)", file: file, line: line) }
        XCTAssertNil(try cord("cut-cord").foreground, "\(host): \(elements)", file: file, line: line)
        XCTAssertNil(elements.first { $0.id == "past-cord" }?.foreground, "\(host): \(elements)", file: file, line: line)
        let ratios = try ["whole-cord", "faint-cord"].map { id in
            let drawn = try cord(id), read = try [drawn.foreground, drawn.background].map { try XCTUnwrap($0, "\(host): \(drawn)", file: file, line: line) }
            return TideHost.Pixels.contrast(UInt32(read[0].dropFirst(), radix: 16)!, UInt32(read[1].dropFirst(), radix: 16)!)
        }
        XCTAssertGreaterThan(ratios[0], 15, host, file: file, line: line)
        XCTAssertEqual(ratios[1], 1.09, accuracy: 0.03, host, file: file, line: line)
    }
}
