import SwiftUI
import XCTest

@testable import TideHost

/// Notes on torn paper, plain buttons of large Arabic:
/// the box their last line is drawn in runs under its letters over the
/// paper's foot, three perforations beside a tab, dots alike on one level.
/// One is whole; one is scrolled under the head of its list, the feet of its
/// last line alone in view; a line limit cuts the third's words. Drawn by
/// the Mac canvas, and by the iOS host from `source`. A 2026-12-23 QA trial
/// (Sabat, iPhone) read the first two cut, by their paper's ragged hairline.
struct TornNotes: View {
    private func note(_ id: String, limit: Int? = nil) -> some View {
        Button {} label: {
            VStack(alignment: .leading, spacing: 4) {
                Text(verbatim: "تنفع، نص كيلو. وشوية نعناع للشاي.").font(.system(size: 36)).lineLimit(limit)
                Text(verbatim: "١٢:٤٥ م").font(.system(size: 58))
            }
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
            .padding(16)
            .frame(width: 344, alignment: .leading)
            .background(alignment: .bottomLeading) {
                SwiftUI.Canvas { context, size in
                    for x in [0, 8, 16] as [CGFloat] { context.fill(Path(CGRect(x: x, y: 0, width: 1, height: 1)), with: .foreground) }
                    context.fill(Path(CGRect(x: 24, y: 0, width: 8, height: size.height)), with: .foreground)
                }
                .frame(width: 32, height: 12).padding(.leading, 60).offset(y: 4)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain).accessibilityIdentifier(id)
    }

    var body: some View {
        VStack(spacing: 16) {
            ScrollView { note("scrolled-note").padding(.bottom, 8) }.defaultScrollAnchor(.bottom).frame(height: 30)
            note("whole-note")
            note("cut-note", limit: 1)
        }
        .foregroundStyle(.black).padding(8).background(.white)
        .environment(\.layoutDirection, .rightToLeft)
    }

    /// This view, as an app's source declares it.
    static var source: String { get throws { try declared("TornNotes") } }

    /// Asserts that of `elements`, a capture of it, only the note whose words
    /// a line limit cuts is `truncated`.
    static func check(_ elements: [Element], _ said: String, file: StaticString = #filePath, line: UInt = #line) throws {
        for id in ["scrolled-note", "whole-note", "cut-note"] {
            let note = try XCTUnwrap(elements.first { $0.id == id }, "\(said): \(id) in \(elements)", file: file, line: line)
            XCTAssertEqual(note.truncated, id == "cut-note", "\(said): \(note)", file: file, line: line)
        }
    }
}
