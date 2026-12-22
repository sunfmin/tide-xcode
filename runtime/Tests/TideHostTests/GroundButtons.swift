import SwiftUI
import XCTest

@testable import TideHost

/// Buttons on a saturated color of the app's own, run up under a clear bar
/// that holds more of them: drawn by the Mac canvas without the bar's, and
/// by the iOS host from `source`. A 2026-12-23 QA trial (Nanduti, iPad) read
/// a bar's `.borderless` + prominent on the wood under it.
struct GroundButtons: View {
    private func add(_ id: String) -> some View {
        Button {} label: { Image(systemName: "plus").frame(width: 44, height: 44).contentShape(Rectangle()) }
            .accessibilityLabel(Text(verbatim: "Add")).accessibilityIdentifier(id)
    }

    var body: some View {
        VStack(spacing: 12) {
            add("borderless").buttonStyle(.borderless)
            add("plain").buttonStyle(.plain)
            add("bordered").buttonStyle(.bordered)
            add("prominent").buttonStyle(.borderedProminent)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background { Color(.sRGB, red: 0xB0 / 255, green: 0x8D / 255, blue: 0x62 / 255).ignoresSafeArea() }
        #if !os(macOS)
        .toolbarBackground(.hidden, for: .navigationBar)
        .toolbar {
            ToolbarItem(placement: .primaryAction) { add("bar-borderless").buttonStyle(.borderless) }
            ToolbarItem(placement: .topBarLeading) { add("bar-disabled").buttonStyle(.borderless).disabled(true) }
            ToolbarItem(placement: .topBarLeading) { Button {} label: { Text(verbatim: "Edit") }.accessibilityIdentifier("bar-stock") }
            ToolbarItem(placement: .primaryAction) { add("bar-prominent").buttonStyle(.borderedProminent) }
        }
        #endif
    }

    /// This view, as an app's source declares it.
    static var source: String { get throws { try declared("GroundButtons") } }

    /// Asserts that of `elements`, a capture of it, the `.borderedProminent`
    /// buttons alone are prominent, all of `ids` drawn.
    static func check(_ elements: [Element], _ ids: [String], _ said: String, file: StaticString = #filePath, line: UInt = #line) {
        let buttons = elements.filter { ids.contains($0.id) }
        XCTAssertEqual(Set(buttons.map(\.id)), Set(ids), "\(said): \(elements)", file: file, line: line)
        XCTAssertEqual(Set(buttons.filter(\.prominent).map(\.id)), Set(ids.filter { $0.hasSuffix("prominent") }), "\(said): \(buttons)", file: file, line: line)
    }
    static let content = ["borderless", "plain", "bordered", "prominent"]
    static let bar = ["bar-borderless", "bar-disabled", "bar-stock", "bar-prominent"]
}
