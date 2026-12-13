import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers
import XCTest

@testable import TideHost

/// What the evidence reads from a frame's pixels: the color a rect shows.
final class EvidenceTests: XCTestCase {
    /// A white PNG `width` by `height`, opaque, with `red` filled red.
    static func png(width: Int, height: Int, red: CGRect) throws -> Data {
        let context = try XCTUnwrap(CGContext(
            data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ))
        context.setFillColor(red: 1, green: 1, blue: 1, alpha: 1)
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        context.setFillColor(red: 1, green: 0, blue: 0, alpha: 1)
        context.fill(red)
        let data = NSMutableData()
        let destination = try XCTUnwrap(CGImageDestinationCreateWithData(data, UTType.png.identifier as CFString, 1, nil))
        CGImageDestinationAddImage(destination, try XCTUnwrap(context.makeImage()), nil)
        XCTAssertTrue(CGImageDestinationFinalize(destination))
        return data as Data
    }

    /// A red run in the middle row of a white frame: the rect over it shows
    /// red, each of its points read where it lies, not elsewhere in the frame.
    func testARectShowsTheColorOfItsOwnPoints() throws {
        let run = CGRect(x: 1, y: 1, width: 2, height: 1)
        let pixels = try XCTUnwrap(TideHost.Pixels(try EvidenceTests.png(width: 4, height: 3, red: run), scale: 1))
        XCTAssertEqual(pixels.dominant(in: run, excluding: []), "#FF0000")
        XCTAssertEqual(pixels.saturatedShare(in: run), 1)
        XCTAssertEqual(pixels.dominant(in: CGRect(x: 0, y: 0, width: 4, height: 3), excluding: []), "#FFFFFF")
    }
}
