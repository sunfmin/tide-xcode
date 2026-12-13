#if canImport(AppKit) && !targetEnvironment(macCatalyst)
import AppKit
import SwiftUI
import XCTest

@testable import TideStarterApp

final class DesignTokensTests: XCTestCase {
    /// A token resolves to its light value in light mode and its dark value in dark mode.
    func testAColorTokenFollowsTheAppearance() {
        func rgb(_ color: Color, _ appearance: NSAppearance.Name) -> [Int] {
            var resolved: NSColor?
            NSAppearance(named: appearance)!.performAsCurrentDrawingAppearance {
                resolved = NSColor(color).usingColorSpace(.sRGB)
            }
            return [resolved!.redComponent, resolved!.greenComponent, resolved!.blueComponent].map { Int(($0 * 255).rounded()) }
        }
        XCTAssertEqual(rgb(DesignTokens.Colors.textPrimary, .aqua), [0x1C, 0x1C, 0x1E])
        XCTAssertEqual(rgb(DesignTokens.Colors.textPrimary, .darkAqua), [0xF2, 0xF2, 0xF7])
    }
}
#endif
