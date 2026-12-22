import SwiftUI
import XCTest

@testable import TideHost

/// Stock `.bordered` buttons of Devanagari words at accessibility3 on a
/// ground of the app's own, light and dark, one of each tinted too faint to
/// read: drawn by the iOS host from `source`. A 2026-12-22 QA trial (iPad,
/// bho) saw the ground outside a pill's round corners read as its words.
struct PillButtons: View {
    private func color(_ rgb: Int) -> Color {
        Color(.sRGB, red: Double(rgb >> 16 & 0xFF) / 255, green: Double(rgb >> 8 & 0xFF) / 255, blue: Double(rgb & 0xFF) / 255)
    }

    private func wall(_ name: String, _ ground: Int, _ accent: Int, _ faint: Int) -> some View {
        VStack {
            ForEach([("words", accent), ("faint", faint)], id: \.0) { id, tint in
                Button {} label: { Text(verbatim: "हिसाब चुकाईं") }
                    .buttonStyle(.bordered).tint(color(tint)).accessibilityIdentifier("\(name)-\(id)")
            }
        }
        .padding(12).background(color(ground))
        .environment(\.colorScheme, name == "dark" ? .dark : .light)
    }

    var body: some View {
        VStack(spacing: 0) {
            wall("light", 0xF4E9D6, 0x97330F, 0xC09070)
            wall("dark", 0x2B241C, 0xFFA98A, 0x80604C)
        }
        .dynamicTypeSize(.accessibility3)
    }

    /// This view, as an app's source declares it.
    static var source: String { get throws { try declared("PillButtons") } }

    /// Asserts what `elements`, a capture of it, say of each button: its
    /// words read in the tint, over the 3:1 large text needs, and a faint
    /// one's under it, neither in the ground's color.
    static func check(_ elements: [Element], _ said: String, file: StaticString = #filePath, line: UInt = #line) throws {
        func rgb(_ hex: String?) throws -> UInt32 { try XCTUnwrap(hex.flatMap { UInt32($0.dropFirst(), radix: 16) }, "\(said): \(elements)", file: file, line: line) }
        for (name, wall) in [("light", UInt32(0xF4E9D6)), ("dark", 0x2B241C)] {
            for id in ["words", "faint"] {
                let button = try XCTUnwrap(elements.first { $0.id == "\(name)-\(id)" }, "\(said): \(elements)", file: file, line: line)
                let text = try rgb(button.foreground), read = TideHost.Pixels.contrast(text, try rgb(button.background))
                XCTAssertGreaterThan(TideHost.Pixels.contrast(text, wall), 1.5, "\(said): the ground read as words: \(button)", file: file, line: line)
                XCTAssertEqual(read >= 3, id == "words", "\(said): \(read): \(button)", file: file, line: line)
            }
        }
    }
}
