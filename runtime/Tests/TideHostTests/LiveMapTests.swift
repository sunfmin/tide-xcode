#if os(macOS)
import AppKit
import MapKit
import SwiftUI
@testable import TideHost
import TideScene
import XCTest

/// A live map is waited for, and said to be missing when it does not come
/// (docs/adr/0058-a-live-map-is-waited-for.md). None of these needs the
/// network.
@MainActor
final class LiveMapTests: XCTestCase {
    /// A picture of 120 by 120: a grid on one color, as MapKit draws before
    /// its tiles come, or streets and blocks of many.
    private func picture(map: Bool, shade: CGFloat = 0) throws -> Data {
        let bitmap = try XCTUnwrap(NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: 120, pixelsHigh: 120, bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true,
            isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 32
        ))
        for x in 0..<120 { for y in 0..<120 {
            let color = map
                ? NSColor(deviceRed: CGFloat(x / 20) / 6, green: CGFloat(y / 20) / 6, blue: shade, alpha: 1)
                : x % 24 == 0 || y % 24 == 0 ? .gray : .white
            bitmap.setColor(color, atX: x, y: y)
        } }
        return try XCTUnwrap(bitmap.representation(using: .png, properties: [:]))
    }

    func testAMapIsWaitedForUntilItsPictureHoldsAMapAndStaysTheSame() throws {
        let grid = try picture(map: false), streets = try picture(map: true), labelled = try picture(map: true, shade: 0.5)
        XCTAssertFalse(LiveMap.holds(grid))
        XCTAssertTrue(LiveMap.holds(streets))
        // A grid that stands still is waited out, and streets whose labels
        // come while they do.
        let start = Date()
        func shown() -> Data { [grid, grid, grid, streets, labelled][min(Int(Date().timeIntervalSince(start) / 0.3), 4)] }
        XCTAssertTrue(LiveMap.settle(within: 60, still: 0.5, pictures: { [shown()] }, turn: { usleep(5000) }))
        let took = Date().timeIntervalSince(start)
        XCTAssertGreaterThanOrEqual(took, 1.7, "its labels, from 1.2 s, for 0.5 s")
        XCTAssertLessThan(took, 30, "no longer than it needs")
    }

    func testAMapWithoutTilesIsNamedAtTheBound() throws {
        let grid = try picture(map: false), streets = try picture(map: true)
        let start = Date()
        XCTAssertFalse(LiveMap.settle(within: 0.5, still: 0.1, pictures: { [streets, grid] }, turn: { usleep(5000) }))
        XCTAssertGreaterThanOrEqual(Date().timeIntervalSince(start), 0.5)
        XCTAssertTrue(LiveMap.settle(within: 0.3, still: 60, pictures: { [streets] }, turn: { usleep(5000) }), "one still drawing is a map")
    }

    /// A command's own turns of the run loop drain the main queue, which
    /// MapKit draws through: in a block of that queue they cannot.
    func testACommandsTurnsOfTheRunLoopDrainTheMainQueue() {
        var drained = false
        let answered = expectation(description: "answered")
        Thread.detachNewThread {
            CommandLoop.answerLine("{\"command\": \"catalog\"}") { _ in
                DispatchQueue.main.async { drained = true }
                RunLoop.main.run(until: Date().addingTimeInterval(0.2))
                XCTAssertTrue(drained)
                return HostReply()
            }
            answered.fulfill()
        }
        wait(for: [answered], timeout: 30)
    }

    /// With MapKit loaded, as here, a screen with no map is not waited for;
    /// a `Map` is found, a picture but for its markers, and each marker's balloon drawn with or without tiles.
    func testTheCanvasFindsTheMapsItsScreenDrawsAndDrawsTheirMarkers() throws {
        _ = NSApplication.shared
        func canvas(_ view: some View) -> TideHost.Canvas {
            let canvas = TideHost.Canvas(Variant("mac", platform: "Mac", width: 400, height: 300), whole: false)
            canvas.place(NSHostingView(rootView: view.frame(width: 400, height: 300)))
            return canvas
        }
        let plain = canvas(Text("No map"))
        defer { plain.close() }
        XCTAssertTrue(plain.maps.isEmpty)
        XCTAssertFalse(plain.settleMaps())
        let place = CLLocationCoordinate2D(latitude: 35.6586, longitude: 139.7454)
        let mapped = canvas(Map(initialPosition: .region(MKCoordinateRegion(center: place, latitudinalMeters: 2000, longitudinalMeters: 2000))) {
            Marker("Tower", coordinate: place).tint(Color(red: 1, green: 0, blue: 1))
        })
        defer { mapped.close() }
        // Kept drawing from when it is drawn, nothing captured: out of sight
        // it would drop its tiles after 5 s.
        let drawn = try XCTUnwrap(mapped.window.contentView.flatMap { TideHost.Canvas.views(in: $0).first { $0 is MKMapView } })
        XCTAssertEqual(drawn.value(forKey: "continueToRenderWhenOccluded") as? Bool, true)
        XCTAssertEqual(mapped.maps.count, 1)
        // The marker's balloon comes some time after its map: 0.1 s and more
        // (macOS 27.2), however few turns that takes.
        let due = Date().addingTimeInterval(5)
        while Date() < due, !TideHost.Canvas.views(in: mapped.window.contentView!).contains(where: { String(describing: type(of: $0)) == "MKMarkerBalloonView" }) {
            mapped.turn()
        }
        let pixels = try XCTUnwrap(NSBitmapImageRep(data: try mapped.png(scale: 1).png))
        var magenta = 0
        for x in 0..<pixels.pixelsWide { for y in 0..<pixels.pixelsHigh {
            guard let color = pixels.colorAt(x: x, y: y) else { continue }
            if color.redComponent > 0.8, color.greenComponent < 0.4, color.blueComponent > 0.8 { magenta += 1 }
        } }
        XCTAssertGreaterThan(magenta, 200, "the balloon in its tint")
        // MapKit's own places are no elements of the app, its marker is.
        let map = try XCTUnwrap(mapped.maps.first)
        let marker = try XCTUnwrap(TideHost.Canvas.views(in: map).first { $0 is MKAnnotationView })
        XCTAssertEqual(LiveMap.own([marker, NSObject()], of: map), [marker])
        XCTAssertEqual(LiveMap.own([NSObject()], of: marker), [], "its balloon's parts")
        XCTAssertEqual(LiveMap.own([marker, map], of: NSView()).count, 2)
        XCTAssertTrue(mapped.drawings.pictures.contains { $0.width == 400 }, "a picture, its colors no container's")
    }
}
#endif
