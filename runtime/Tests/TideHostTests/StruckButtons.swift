import Foundation
import SwiftUI
import XCTest

@testable import TideHost

/// A balance's pan and the capsule under it, one plain button whose label
/// draws both, the pan a brass `Canvas`, its sheen going round it to a dark
/// lip; the sum struck over the pan is another element's, once as it is read
/// and once upside down, hidden from VoiceOver. Under it the same with the
/// capsule's words too faint: drawn by the Mac canvas as they are, and by the
/// iOS host from `source`. A 2026-12-24 QA trial (iPhone and Mac) saw white
/// words on indigo read in the brass's colors, 1.24:1. With no sheen or no
/// lip the brass was never read, and the test proves nothing.
struct StruckButtons: View {
    private func color(_ rgb: Int) -> Color {
        Color(.sRGB, red: Double(rgb >> 16 & 0xFF) / 255, green: Double(rgb >> 8 & 0xFF) / 255, blue: Double(rgb & 0xFF) / 255)
    }

    private var pan: some View {
        Canvas { context, size in
            let box = CGRect(origin: .zero, size: size), centre = CGPoint(x: box.midX, y: box.midY)
            let sheen = Gradient(colors: [0xDBB05C, 0xE8C475, 0xE6BF6E, 0xFCE8AD, 0xEDCC80, 0xDBB05C].map(color))
            context.fill(Path(ellipseIn: box), with: .conicGradient(sheen, center: centre))
            context.stroke(Path(ellipseIn: box.insetBy(dx: 2, dy: 2)), with: .color(color(0x8A6420)), lineWidth: 4)
        }
        .frame(width: 270, height: 270)
    }

    private var sum: some View {
        HStack(alignment: .firstTextBaseline, spacing: 4) {
            Text(verbatim: "8.7").font(.system(size: 60, weight: .semibold, design: .serif))
            Text(verbatim: "g").font(.system(size: 25, weight: .semibold, design: .serif))
        }
        .fixedSize().foregroundStyle(color(0x2A1C0F)).frame(height: 43)
    }

    private func balance(_ id: String, words: Int) -> some View {
        Button {} label: {
            VStack(spacing: 8) {
                pan
                Text(verbatim: "It Hangs Level").font(.system(size: 17, weight: .semibold)).foregroundStyle(color(words))
                    .frame(width: 160, height: 50).background { Capsule().fill(color(0x2D3F8C)) }
            }
        }
        .buttonStyle(.plain).accessibilityLabel(Text(verbatim: "It Hangs Level")).accessibilityIdentifier(id)
        .overlay(alignment: .top) {
            ZStack {
                sum.accessibilityElement(children: .ignore).accessibilityLabel(Text(verbatim: "8.7 g")).accessibilityAddTraits(.isStaticText)
                    .accessibilityIdentifier("\(id)-sum").offset(y: 100)
                sum.accessibilityHidden(true).offset(y: 100).rotationEffect(.degrees(180))
            }
            .frame(width: 270, height: 270).allowsHitTesting(false)
        }
    }

    var body: some View {
        VStack(spacing: 8) {
            balance("level", words: 0xFFFFFF)
            balance("faint-level", words: 0x5566A8)
        }
        .dynamicTypeSize(.large)
    }

    /// This view, as an app's source declares it.
    static var source: String { get throws { try declared("StruckButtons") } }

    /// Asserts what `elements`, a capture of it, say of each button: its
    /// capsule's words on its capsule, the faint ones as faint as they are,
    /// and never the pan's brass or the sum; the sum's own words are read.
    static func check(_ elements: [Element], _ said: String, file: StaticString = #filePath, line: UInt = #line) throws {
        func rgb(_ hex: String?) throws -> UInt32 { try XCTUnwrap(hex.flatMap { UInt32($0.dropFirst(), radix: 16) }, "\(said): \(elements)", file: file, line: line) }
        for (id, contrast) in [("level", 9.6), ("faint-level", 1.7)] {
            let button = try XCTUnwrap(elements.first { $0.id == id }, "\(said): \(elements)", file: file, line: line)
            let (text, on) = (try rgb(button.foreground), try rgb(button.background))
            XCTAssertEqual(TideHost.Pixels.contrast(on, 0x2D3F8C), 1, accuracy: 0.1, "\(said): \(button)", file: file, line: line)
            XCTAssertEqual(TideHost.Pixels.contrast(text, on), contrast, accuracy: 0.4, "\(said): \(button)", file: file, line: line)
            let sum = try XCTUnwrap(elements.first { $0.id == "\(id)-sum" }, "\(said): \(elements)", file: file, line: line)
            XCTAssertGreaterThan(TideHost.Pixels.contrast(try rgb(sum.foreground), try rgb(sum.background)), 7, "\(said): \(sum)", file: file, line: line)
        }
    }
}
