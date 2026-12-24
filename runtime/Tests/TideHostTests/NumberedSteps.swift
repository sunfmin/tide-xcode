import SwiftUI
import XCTest

@testable import TideHost

/// Numbered steps, each its number on a disc and its sentence beside it on
/// the page, joined for VoiceOver: over a plain page, and over a `Canvas`
/// that draws the page's grain, light and dark. One reads whole, one's
/// sentence is pale on the page, one's number is pale on its disc. Drawn by
/// the Mac canvas, and by the iOS host from `source`. A 2026-12-24 QA trial
/// (Moscje, iPhone) read the sentence on the disc, 1.09:1.
struct NumberedSteps: View {
    @Environment(\.colorScheme) private var scheme

    private func color(_ light: Int, _ dark: Int) -> Color {
        let rgb = scheme == .dark ? dark : light
        return Color(.sRGB, red: Double(rgb >> 16 & 0xFF) / 255, green: Double(rgb >> 8 & 0xFF) / 255, blue: Double(rgb & 0xFF) / 255)
    }

    private var page: Color { color(0xD9B27C, 0x3A2C20) }
    private var ink: Color { color(0x211208, 0xF6F1E8) }

    private func step(_ id: String, number: Color, words: Color) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(verbatim: "1").font(.system(size: 15, weight: .semibold)).foregroundStyle(number)
                .frame(minWidth: 26, minHeight: 26).background(ink, in: Circle())
            Text(verbatim: "Slide the brass bead to the eye before anything else.").font(.system(size: 17)).foregroundStyle(words)
        }
        .accessibilityElement(children: .combine).accessibilityIdentifier(id)
    }

    private func steps(_ ground: String) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            step(ground + "-reads", number: page, words: ink)
            step(ground + "-pale-words", number: page, words: color(0xB08A58, 0x6A5A4C))
            step(ground + "-pale-number", number: color(0x4A3A30, 0xC8C0B4), words: ink)
        }
        .padding(12).frame(width: 340, alignment: .leading)
    }

    var body: some View {
        VStack(spacing: 0) {
            steps("plain").background(page)
            steps("grain").background {
                SwiftUI.Canvas { context, size in
                    context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(page))
                    for n in 0..<120 {
                        let at = CGPoint(x: CGFloat(n * 73 % 340), y: CGFloat(n * 47 % 230))
                        context.fill(Path(ellipseIn: CGRect(origin: at, size: CGSize(width: 5, height: 2))), with: .color(ink.opacity(0.15)))
                    }
                }
                .accessibilityHidden(true)
            }
        }
        .dynamicTypeSize(.large)
    }

    /// This view, as an app's source declares it.
    static var source: String { get throws { try declared("NumberedSteps") } }

    /// Asserts that `elements`, a capture of it, read each step as its
    /// fainter text reads on its own ground: a pale one under the 4.5:1 the
    /// rule asks, as an iPhone's sharpened edges read 3.3:1 of ink drawn at 2.
    static func check(_ elements: [Element], _ said: String, file: StaticString = #filePath, line: UInt = #line) throws {
        for ground in ["plain", "grain"] {
            for (id, reads) in [("reads", true), ("pale-words", false), ("pale-number", false)] {
                let step = try XCTUnwrap(elements.first { $0.id == "\(ground)-\(id)" }, "\(said): \(elements)", file: file, line: line)
                let contrast = try contrast(of: step, said, file: file, line: line)
                if reads { XCTAssertGreaterThan(contrast, 7, "\(said): \(step)", file: file, line: line) } else { XCTAssertLessThan(contrast, 4.5, "\(said): \(step)", file: file, line: line) }
            }
        }
    }

    /// The contrast `element` is measured at.
    static func contrast(of element: Element, _ said: String = "", file: StaticString = #filePath, line: UInt = #line) throws -> Double {
        func rgb(_ hex: String?) throws -> UInt32 { try XCTUnwrap(hex.flatMap { UInt32($0.dropFirst(), radix: 16) }, "\(said): \(element)", file: file, line: line) }
        return TideHost.Pixels.contrast(try rgb(element.foreground), try rgb(element.background))
    }
}
