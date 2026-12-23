import AppKit
import SwiftUI
import TideScene
import XCTest

@testable import TideHost

/// The borders a Mac capture draws: SwiftUI gives a stroked rounded shape
/// to its layer's own border, which `cacheDisplay` draws wrong where its
/// continuous corners meet.
@MainActor
final class BorderTests: XCTestCase {
    /// `shape` stroked 1.5 pt white on a black window, 120 by 28 pt from
    /// (40, 40): the capture's pixels, and `cacheDisplay`'s own drawing of
    /// the same window after it.
    private func drawn(_ shape: some InsettableShape) throws -> (capture: NSBitmapImageRep, plain: NSBitmapImageRep) {
        let canvas = Canvas(Variant("mac", platform: "Mac", width: 200, height: 108), whole: false)
        defer { canvas.close() }
        canvas.place(NSHostingView(rootView: Color.clear.frame(width: 120, height: 28)
            .overlay { shape.strokeBorder(.white, lineWidth: 1.5) }
            .padding(40).background(.black).ignoresSafeArea()))
        let capture = try XCTUnwrap(NSBitmapImageRep(data: canvas.png().png))
        let view = try XCTUnwrap(canvas.window.contentView)
        let plain = try XCTUnwrap(NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: Int(view.bounds.width) * 2, pixelsHigh: Int(view.bounds.height) * 2, bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true,
            isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 32))
        plain.size = view.bounds.size
        view.cacheDisplay(in: view.bounds, to: plain)
        return (capture, plain)
    }

    /// How bright each pixel around the shape is, by its point in the shape.
    private func levels(_ image: NSBitmapImageRep) throws -> [(point: CGPoint, level: Double)] {
        try (70..<330).flatMap { x in
            try (70..<146).map { y in
                (CGPoint(x: (Double(x) + 0.5) / 2 - 40, y: (Double(y) + 0.5) / 2 - 40), try Double(XCTUnwrap(image.colorAt(x: x, y: y)).redComponent))
            }
        }
    }

    /// A pill's border lies inside its own curve, and all along it, as the
    /// window server draws it: never the bars `cacheDisplay` leaves at its
    /// two ends.
    func testAMacCaptureDrawsAPillsBorderInsideItsOwnCurve() throws {
        func check(_ name: String, _ shape: some InsettableShape) throws {
            let bounds = CGRect(x: 0, y: 0, width: 120, height: 28)
            // A pixel the curve crosses is partly drawn: half a point is left for it.
            let outside = shape.inset(by: -0.5).path(in: bounds), middle = shape.inset(by: 0.5).path(in: bounds), inside = shape.inset(by: 1).path(in: bounds)
            let levels = try levels(try drawn(shape).capture)
            XCTAssertEqual(levels.filter { $0.level > 0.1 && !outside.contains($0.point) }.map(\.point), [], "\(name): drawn outside its curve")
            let ring = levels.filter { middle.contains($0.point) && !inside.contains($0.point) }
            XCTAssertFalse(ring.isEmpty)
            XCTAssertEqual(ring.filter { $0.level < 0.4 }.map(\.point), [], "\(name): not drawn along its curve")
        }
        try check("capsule", Capsule())
        try check("radius 14", RoundedRectangle(cornerRadius: 14))
    }

    /// A border whose corners do not meet is left to `cacheDisplay`, and a
    /// pill's layer is given back as it was: drawn again, it has its bars.
    func testAMacCaptureLeavesOtherBordersAndTheLayersAsTheyWere() throws {
        let small = try drawn(RoundedRectangle(cornerRadius: 8))
        let moved = zip(try levels(small.capture), try levels(small.plain)).filter { abs($0.level - $1.level) > 0.01 }
        XCTAssertEqual(moved.map(\.0.point), [])
        let pill = try levels(try drawn(Capsule()).plain)
        XCTAssertTrue(pill.contains { $0.level > 0.9 && !Capsule().inset(by: -0.5).path(in: CGRect(x: 0, y: 0, width: 120, height: 28)).contains($0.point) })
    }
}
