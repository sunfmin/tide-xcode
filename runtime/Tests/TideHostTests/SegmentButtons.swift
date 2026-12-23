import SwiftUI
import XCTest

@testable import TideHost

/// Segmented pickers of three, each with another segment chosen, over a
/// gradient of the app's own, one at the stock size, beside one
/// `.borderedProminent` button: drawn by the iOS host from `source`. A
/// 2026-12-24 QA trial (Kelir, iPad) read the segments not chosen prominent
/// by the ground their clear track shows.
struct SegmentButtons: View {
    private let words = ["Calm", "Stern", "Moved"]

    private func picker(chosen: Int) -> some View {
        Picker(selection: .constant(chosen)) {
            ForEach(0..<3) { Text(verbatim: words[$0]).tag($0) }
        } label: { Text(verbatim: "Mood") }
        .pickerStyle(.segmented)
    }

    var body: some View {
        VStack(spacing: 16) {
            ForEach(0..<3) { picker(chosen: $0).controlSize(.extraLarge) }
            picker(chosen: 1)
            Button {} label: { Text(verbatim: "Say It") }.buttonStyle(.borderedProminent).accessibilityIdentifier("say")
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background {
            LinearGradient(
                colors: [Color(.sRGB, red: 0xE8 / 255, green: 0x9A / 255, blue: 0x2E / 255), Color(.sRGB, red: 0xB0 / 255, green: 0x3A / 255, blue: 0x1E / 255)],
                startPoint: .leading, endPoint: .trailing
            )
            .ignoresSafeArea()
        }
    }

    /// This view, as an app's source declares it.
    static var source: String { get throws { try declared("SegmentButtons") } }

    /// Asserts that `elements`, a capture of it, read each segment as a
    /// `tab` with no text color, the chosen one selected, and the button
    /// alone as prominent.
    static func check(_ elements: [Element], _ said: String, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertEqual(elements.filter(\.prominent).map(\.id), ["say"], "\(said): \(elements)", file: file, line: line)
        let segments = elements.filter { $0.role == "tab" }
        XCTAssertEqual(segments.count, 12, "\(said): \(elements)", file: file, line: line)
        XCTAssertEqual(segments.indices.filter { segments[$0].selected }, [0, 4, 8, 10], "\(said): \(segments)", file: file, line: line)
        XCTAssertEqual(segments.compactMap(\.foreground), [], "\(said): \(segments)", file: file, line: line)
    }
}
