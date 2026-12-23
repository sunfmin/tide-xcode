import SwiftUI
import XCTest

@testable import TideHost

/// Turns of a thread, plain buttons on a `Canvas` that runs across from the
/// lamp's light to the cloth's dusk, 1.6:1, their words ending in a chevron
/// set in them, over a smaller line: `turned`, each is a row of two lines,
/// where before it was the newest, drawn large by another view. One's words
/// are whole; a line limit cuts the other's. Drawn by the Mac canvas, and by
/// the iOS host from `source`. A 2026-12-24 QA trial (Kelir, iPad and Mac)
/// read a whole one cut: the ground, past the ink's contrast at its dark
/// side, joined its lines into one.
struct TurnedRows: View {
    var turned: Bool

    private func turn(_ id: String, limit: Int? = nil) -> some View {
        Button {} label: {
            if turned {
                HStack(spacing: 10) {
                    words(size: 15, limit: limit).frame(width: 335, alignment: .leading)
                    Circle().frame(width: 31, height: 36).accessibilityHidden(true)
                }
            } else {
                words(size: 26, limit: limit).fontWeight(.medium)
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(verbatim: "Kresna. You bring home the morning. Stand up, Arjuna. The sun will not wait for you."))
        .accessibilityIdentifier(id)
    }

    private func words(size: CGFloat, limit: Int?) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            (Text(verbatim: "You bring home the morning. Stand up, Arjuna. The sun will not wait for you.\u{2060}\u{00A0}")
                + Text(Image(systemName: "chevron.forward")).font(.system(size: 10, weight: .semibold)))
                .font(.system(size: size, design: .serif)).lineLimit(limit)
            Text(verbatim: "Tonight · Stern").font(.system(size: 12))
        }
        .multilineTextAlignment(.leading)
        .fixedSize(horizontal: false, vertical: true)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            turn("whole-turn")
            turn("cut-turn", limit: 1)
        }
        .frame(width: 376, alignment: .leading)
        .foregroundStyle(Color(.sRGB, red: 0x5E / 255, green: 0x41 / 255, blue: 0x22 / 255))
        .background {
            SwiftUI.Canvas { context, size in
                let light = Gradient(colors: [Color(.sRGB, red: 1, green: 0xF4 / 255, blue: 0xD2 / 255), Color(.sRGB, red: 0xEA / 255, green: 0xCC / 255, blue: 0x8F / 255)])
                context.fill(Path(CGRect(origin: .zero, size: size)), with: .linearGradient(light, startPoint: .zero, endPoint: CGPoint(x: size.width, y: 0)))
            }
            .accessibilityHidden(true)
        }
    }

    /// This view, as an app's source declares it.
    static var source: String { get throws { try declared("TurnedRows") } }

    /// Asserts that of `elements`, a capture of it turned, only the row whose
    /// words a line limit cuts is `truncated`.
    static func check(_ elements: [Element], _ said: String, file: StaticString = #filePath, line: UInt = #line) throws {
        for id in ["whole-turn", "cut-turn"] {
            let turn = try XCTUnwrap(elements.first { $0.id == id }, "\(said): \(id) in \(elements)", file: file, line: line)
            XCTAssertEqual([turn.truncated, turn.broken == true], [id == "cut-turn", false], "\(said): \(turn)", file: file, line: line)
        }
    }
}
