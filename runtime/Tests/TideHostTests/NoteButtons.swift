import Foundation
import SwiftUI
import XCTest

@testable import TideHost

/// A note pegged to a rope, dark and right to left: a plain button of texts
/// in cream, tan and light blue over a torn paper, a filled `Shape` with a
/// hairline outline and a soft shadow, a clip over its top, and under it the
/// same with its hour too faint to read: drawn by the Mac canvas as they
/// are, and by the iOS host from `source`. A 2026-12-23 QA trial (iPad, ar)
/// saw a clothes peg's foot read as its words.
struct NoteButtons: View {
    private struct Torn: Shape {
        func path(in rect: CGRect) -> Path {
            var path = Path()
            path.move(to: CGPoint(x: rect.minX, y: rect.minY + 1))
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.maxX - 1, y: rect.maxY - 1))
            let teeth = max(8, Int(rect.width / 9))
            for tooth in 1..<teeth {
                path.addLine(to: CGPoint(x: rect.maxX - rect.width * CGFloat(tooth) / CGFloat(teeth), y: rect.maxY - [0, 1.6, 0.5, 2, 0.9][tooth % 5]))
            }
            path.addLine(to: CGPoint(x: rect.minX + 1, y: rect.maxY))
            path.closeSubpath()
            return path
        }
    }

    private func color(_ rgb: Int) -> Color {
        Color(.sRGB, red: Double(rgb >> 16 & 0xFF) / 255, green: Double(rgb >> 8 & 0xFF) / 255, blue: Double(rgb & 0xFF) / 255)
    }

    private func line(_ name: String, _ price: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(verbatim: name)
            Spacer(minLength: 8)
            Text(verbatim: price).monospacedDigit()
        }
        .font(.subheadline).foregroundStyle(color(0xD8C6AC))
    }

    /// A clip over the paper's top, two thirds of it above: a picture that is
    /// not the note's own. Its foot, in the box of the words under it and
    /// clear of their letters, is ribbed, ink as wide as words are; its body,
    /// a red as light as the paper, parts that from the paper's outline.
    private var clip: some View {
        Canvas { context, size in
            context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(color(0x7A231C)))
            for x in stride(from: 0, to: size.width, by: 5.5) {
                context.fill(Path(CGRect(x: x, y: 33, width: 3, height: size.height - 33)), with: .color(color(0x20140A)))
            }
        }
        .frame(width: 25, height: 46).offset(y: -29)
    }

    private func note(_ id: String, hour: Int) -> some View {
        Button {} label: {
            VStack(alignment: .leading, spacing: 4) {
                Text(verbatim: "مفيش دمياطي لحد الخميس.").font(.title.weight(.semibold)).foregroundStyle(color(0xFBF3DF))
                line("شاي ناعم، علبة", "٤٥ جنيه")
                line("الباقي", "١٥٥ جنيه")
                (Text(verbatim: "النهارده، ١٢:٣٨ م\u{2060}\u{00A0}") + Text(Image(systemName: "chevron.forward")).font(.caption2.weight(.semibold)))
                    .font(.subheadline).foregroundStyle(color(hour))
            }
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background {
                Torn().fill(color(0x523D2C))
                    .overlay(alignment: .leading) { Rectangle().fill(color(0x7A231C)).frame(width: 6) }
                    .clipShape(Torn())
                    .overlay { Torn().stroke(color(0x20140A).opacity(0.35), lineWidth: 0.7) }
                    .shadow(color: .black.opacity(0.32), radius: 3, x: 2, y: 3)
            }
            .overlay(alignment: .top) { clip }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain).accessibilityIdentifier(id)
    }

    var body: some View {
        VStack(spacing: 24) {
            note("note", hour: 0x9CCBFF)
            note("faint-note", hour: 0x7A6450)
        }
        .frame(maxWidth: 368).padding(16).background(color(0x2A231C))
        .environment(\.colorScheme, .dark).environment(\.layoutDirection, .rightToLeft)
        .environment(\.locale, Locale(identifier: "ar-EG"))
        .dynamicTypeSize(.large)
    }

    /// This view, as an app's source declares it.
    static var source: String { get throws { try declared("NoteButtons") } }

    /// Asserts what `elements`, a capture of it, say of each note: its words
    /// read in a color of theirs, lighter than the paper, the faint hour as
    /// faint as it is, never the outline's or the clip's, darker than the paper.
    static func check(_ elements: [Element], _ said: String, file: StaticString = #filePath, line: UInt = #line) throws {
        func rgb(_ hex: String?) throws -> UInt32 { try XCTUnwrap(hex.flatMap { UInt32($0.dropFirst(), radix: 16) }, "\(said): \(elements)", file: file, line: line) }
        for id in ["note", "faint-note"] {
            let button = try XCTUnwrap(elements.first { $0.id == id }, "\(said): \(elements)", file: file, line: line)
            let (text, on) = (try rgb(button.foreground), try rgb(button.background))
            XCTAssertGreaterThan(TideHost.Pixels.contrast(text, 0), TideHost.Pixels.contrast(on, 0), "\(said): a drawing read as words: \(button)", file: file, line: line)
            XCTAssertEqual(TideHost.Pixels.contrast(text, on) >= 3, id == "note", "\(said): \(button)", file: file, line: line)
        }
    }
}
