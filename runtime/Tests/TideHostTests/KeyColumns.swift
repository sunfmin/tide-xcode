import SwiftUI
import XCTest

@testable import TideHost

/// Keys, each one plain button whose label is a column of its name and a
/// line under it, too wide for the column: in the room of one line it is
/// drawn "Сӕрдын ӕй хъ…"; fixed in its height, it wraps whole. Drawn by the
/// iOS host from `source`. A 2026-12-23 QA trial's (Dagal, iPad at
/// accessibility3, os).
struct KeyColumns: View {
    private func key(_ id: String, wraps: Bool) -> some View {
        Button {} label: {
            VStack(spacing: 4) {
                Text(verbatim: "Куырой").font(.system(size: 30, weight: .semibold))
                Text(verbatim: "Сӕрдын ӕй хъӕуы").font(.system(size: 36)).fixedSize(horizontal: false, vertical: wraps)
            }
            .frame(width: 240, height: 90)
        }
        .buttonStyle(.plain).accessibilityIdentifier(id)
    }

    var body: some View {
        VStack(spacing: 80) {
            key("cut-key", wraps: false)
            key("whole-key", wraps: true)
        }
        .foregroundStyle(.black).padding(40).background(.white)
    }

    /// This view, as an app's source declares it.
    static var source: String { get throws { try declared("KeyColumns") } }

    /// Asserts that of `elements`, a capture of it, only the key whose line
    /// is drawn cut is `truncated`, and neither is `broken`.
    static func check(_ elements: [Element], _ said: String, file: StaticString = #filePath, line: UInt = #line) throws {
        for id in ["cut-key", "whole-key"] {
            let key = try XCTUnwrap(elements.first { $0.id == id }, "\(said): \(id) in \(elements)", file: file, line: line)
            XCTAssertEqual([key.role, key.label], ["button", "Куырой, Сӕрдын ӕй хъӕуы"], "\(said): \(key)", file: file, line: line)
            XCTAssertEqual([key.truncated, key.broken == true], [id == "cut-key", false], "\(said): \(key)", file: file, line: line)
        }
    }
}
