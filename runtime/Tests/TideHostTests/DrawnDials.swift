import Foundation
import SwiftUI
import XCTest

@testable import TideHost

/// A value the app draws and names itself, as a figure and as controls one
/// adjusts, beside the platform's own slider: drawn by the iOS host from
/// `source`.
struct DrawnDials: View {
    @State private var angle = 25.4

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            dial.accessibilityElement(children: .ignore)
                .accessibilityLabel(Text(verbatim: "Reading")).accessibilityValue(Text(verbatim: "25.4")).accessibilityIdentifier("figure")
            dial.accessibilityElement(children: .ignore)
                .accessibilityLabel(Text(verbatim: "Drawn")).accessibilityValue(Text(verbatim: "25.4"))
                .accessibilityAdjustableAction { angle += $0 == .increment ? 1 : -1 }.accessibilityIdentifier("adjustable")
            dial.accessibilityRepresentation {
                Slider(value: $angle, in: 0...45) { Text(verbatim: "Represented") }
                    .accessibilityValue(Text(verbatim: "25.4 degrees")).accessibilityIdentifier("represented")
            }
            Slider(value: $angle, in: 0...45) { Text(verbatim: "Stock") }
                .accessibilityValue(Text(verbatim: "25.4 degrees")).accessibilityIdentifier("stock")
        }
        .padding()
    }

    private var dial: some View { Circle().fill(.orange).frame(width: 60, height: 60) }

    /// This view, as a file of an app declares it.
    static var source: String { get throws { try declared("DrawnDials") } }

    /// Each is read by what it is and with the value the app gives it.
    static func check(_ elements: [Element], _ host: String, file: StaticString = #filePath, line: UInt = #line) throws {
        let read = ["figure", "adjustable", "represented", "stock"].map { id in
            elements.first { $0.id == id }.map { "\(id): \($0.role), \($0.value ?? "no value")" } ?? "\(id): no element"
        }
        XCTAssertEqual(read, [
            "figure: progress, 25.4", "adjustable: slider, 25.4", "represented: slider, 25.4 degrees", "stock: slider, 25.4 degrees",
        ], host, file: file, line: line)
    }
}
