import AppKit
import SwiftUI
import TideScene
import XCTest

@testable import TideHost

/// The filters a Mac capture draws: SwiftUI gives `.colorMultiply` and its
/// kind to its view's layer, whose filters `cacheDisplay` leaves out.
@MainActor
final class FilterTests: XCTestCase {
    private let tint = Color(red: 0.15, green: 0.5, blue: 0.7)
    /// A `Canvas` and a `Text` side by side, 60 pt squares.
    private var subject: some View {
        HStack(spacing: 0) {
            SwiftUI.Canvas { context, size in
                context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(Color(red: 0.9, green: 0.6, blue: 0.3)))
                // Its top left, which tells which way up it is drawn.
                context.fill(Path(CGRect(x: 0, y: 0, width: 10, height: 10)), with: .color(.black))
            }
            .frame(width: 60, height: 60)
            Text(verbatim: "\u{2588}").font(.system(size: 60)).foregroundStyle(Color(red: 0.2, green: 0.5, blue: 0.8)).frame(width: 60, height: 60)
        }
    }

    private func canvas(_ view: some View, dark: Bool = false) -> TideHost.Canvas {
        let canvas = TideHost.Canvas(Variant("mac", platform: "Mac", width: 200, height: 140, dark: dark), whole: false)
        let ground = dark ? Color(red: 0.1, green: 0.15, blue: 0.2) : Color(red: 0.8, green: 0.85, blue: 0.7)
        canvas.place(NSHostingView(rootView: ZStack { ground; view }.frame(width: 200, height: 140).ignoresSafeArea()))
        return canvas
    }

    /// The capture's color at each of `points` of the window.
    private func colors(_ canvas: TideHost.Canvas, _ points: [(Int, Int)]) throws -> [[Int]] {
        let image = try XCTUnwrap(NSBitmapImageRep(data: canvas.png().png))
        return points.map { x, y in
            var pixel = [Int](repeating: 0, count: 5)
            image.getPixel(&pixel, atX: x * 2, y: y * 2)
            return Array(pixel[0..<3])
        }
    }

    private func near(_ drawn: [[Int]], _ window: [[Int]]) -> Bool {
        zip(drawn, window).allSatisfy { zip($0, $1).allSatisfy { abs($0 - $1) <= 2 } }
    }

    /// Each filter is drawn as a window on the screen shows it: the colors
    /// of the drawing, the text and the ground beside them, photographed off
    /// that window (`CGWindowListCreateImage`, macOS 27.3), light and dark.
    /// The black corner stands at the drawing's top left.
    func testAMacCaptureDrawsAFilteredViewAsAWindowDoes() throws {
        let (light, dark) = ([204, 217, 179], [25, 38, 51])
        let cases: [(name: String, view: AnyView, drawing: [Int], text: [Int])] = [
            ("colorMultiply", AnyView(subject.colorMultiply(tint)), [34, 77, 54], [8, 64, 143]),
            ("saturation", AnyView(subject.saturation(0.3)), [183, 160, 138], [97, 120, 143]),
            ("brightness", AnyView(subject.brightness(-0.3)), [152, 77, 0], [0, 51, 127]),
            ("contrast", AnyView(subject.contrast(0.4)), [168, 138, 107], [97, 128, 158]),
            ("hueRotation", AnyView(subject.hueRotation(.degrees(90))), [77, 196, 98], [204, 84, 183]),
            ("grayscale", AnyView(subject.grayscale(0.8)), [177, 162, 146], [104, 119, 134]),
            ("colorInvert", AnyView(subject.colorInvert()), [26, 102, 178], [204, 128, 51]),
            ("two of them", AnyView(subject.colorMultiply(tint).brightness(0.2)), [85, 128, 105], [59, 115, 194]),
        ]
        for isDark in [false, true] {
            for (name, view, drawing, text) in cases {
                let canvas = canvas(view, dark: isDark)
                defer { canvas.close() }
                let drawn = try colors(canvas, [(70, 80), (130, 70), (20, 70)])
                XCTAssertTrue(near(drawn, [drawing, text, isDark ? dark : light]), "\(name), dark \(isDark): \(drawn)")
                let corner = try colors(canvas, [(45, 45), (45, 95)])
                XCTAssertFalse(near([corner[0]], [drawing]), "\(name): no corner at the top left")
                XCTAssertTrue(near([corner[1]], [drawing]), "\(name): \(corner[1]) at the bottom left")
                XCTAssertEqual(canvas.undrawn, [], name)
            }
        }
    }

    /// A blur spreads past the view's sides as far as a window's does, but
    /// an opaque one ends at them; a view's opacity and its blend mode are
    /// laid on once, over its filter.
    func testAMacCaptureCompositesAFilteredViewAsAWindowDoes() throws {
        let block = Color(red: 0.9, green: 0.6, blue: 0.3).frame(width: 120, height: 60)
        let drawing = SwiftUI.Canvas { context, size in
            context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(Color(red: 0.9, green: 0.6, blue: 0.3)))
        }.frame(width: 120, height: 60)
        let ground = [204, 217, 179]
        func drawn(_ view: some View, _ points: [(Int, Int)]) throws -> [[Int]] {
            let canvas = canvas(view)
            defer { canvas.close() }
            return try colors(canvas, points)
        }
        // At the middle, 2 points inside its foot, 2 points outside, and clear of it.
        let points = [(100, 70), (100, 97), (100, 102), (100, 130)]
        for (name, blurred) in [("a color", AnyView(block.blur(radius: 4))), ("a drawing", AnyView(drawing.blur(radius: 4)))] {
            let blur = try drawn(blurred, points)
            XCTAssertTrue(near([blur[0], blur[3]], [[229, 153, 77], ground]), "\(name): \(blur)")
            XCTAssertTrue(blur[1][2] > 90 && blur[2][2] > blur[1][2] + 20 && blur[2][2] < 170, "\(name): \(blur)")
        }
        let opaque = try drawn(drawing.blur(radius: 4, opaque: true), points)
        XCTAssertTrue(near(opaque, [[229, 153, 77], [229, 153, 77], ground, ground]), "\(opaque)")
        // Half of [34, 77, 54] over the ground, and it multiplied by the ground.
        let faint = try drawn(drawing.colorMultiply(tint).opacity(0.5), [points[0]])
        XCTAssertTrue(near(faint, [[119, 147, 116]]), "\(faint)")
        let blended = try drawn(drawing.colorMultiply(tint).blendMode(.multiply), [points[0]])
        XCTAssertTrue(near(blended, [[27, 66, 38]]), "\(blended)")
    }

    /// A shadow is filtered with the view that casts it, as far from it and
    /// as soft as the same view's unfiltered.
    func testAFilteredViewsShadowLiesWhereItsOwnDoes() throws {
        let cast = Color.white.frame(width: 60, height: 40).shadow(color: .black, radius: 4, y: 40)
        let (plain, filtered) = (canvas(cast), canvas(cast.colorMultiply(.white).saturation(0.5)))
        defer { plain.close(); filtered.close() }
        // The view, its shadow's middle, the shadow's soft foot, and clear of it.
        let points = [(100, 70), (100, 110), (100, 130), (100, 139)]
        let (own, drawn) = (try colors(plain, points), try colors(filtered, points))
        XCTAssertTrue(near([own[0], own[1], own[3]], [[255, 255, 255], [0, 0, 0], [204, 217, 179]]), "\(own)")
        XCTAssertTrue(near(drawn, own), "\(drawn), unfiltered \(own)")
    }

    /// A filtered scroll view in a sidebar is drawn filtered, its content
    /// neither left out nor drawn over by itself, unfiltered.
    func testAMacCaptureDrawsASidebarsFilteredScrollView() throws {
        let tall = SwiftUI.Canvas { context, size in
            context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(Color(red: 0.9, green: 0.6, blue: 0.3)))
        }.frame(height: 900)
        // Without its indicators, vibrant layers no filter is drawn over.
        for (name, sidebar) in [("a scroll view", AnyView(ScrollView(showsIndicators: false) { tall }.colorMultiply(tint))),
                                ("a list", AnyView(List { tall }.scrollIndicators(.never).colorMultiply(tint)))] {
            let canvas = TideHost.Canvas(Variant("mac", platform: "Mac", width: 800, height: 600, dark: false), whole: false)
            defer { canvas.close() }
            canvas.place(NSHostingView(rootView: NavigationSplitView { sidebar } detail: { Color.white }))
            let drawn = try colors(canvas, [(100, 300)])
            XCTAssertTrue(near(drawn, [[34, 77, 54]]), "\(name): \(drawn)")
            XCTAssertEqual(canvas.undrawn, [], name)
        }
    }

    /// The colors a capture's evidence gives a text, which `contrast` reads,
    /// are the filtered ones.
    func testATextsColorsAreReadFiltered() throws {
        _ = NSApplication.shared
        Accessibility.enable()
        let canvas = canvas(Text(verbatim: "Dusk").font(.system(size: 30, weight: .black)).foregroundStyle(Color(red: 0.4, green: 0.2, blue: 0)).padding(20)
            .background { SwiftUI.Canvas { context, size in context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(.white)) } }
            .compositingGroup().colorMultiply(tint))
        defer { canvas.close() }
        let elements = Evidence.elements(canvas.found(), png: try canvas.png().png, scale: 2, window: canvas.size, drawings: canvas.drawings)
        let element = try XCTUnwrap(elements.first { $0.label == "Dusk" }, "\(elements)")
        let read = [element.foreground, element.background].map { color in
            let value = color.flatMap { Int($0.dropFirst(), radix: 16) } ?? 0
            return [value >> 16, value >> 8 & 255, value & 255]
        }
        XCTAssertTrue(near(read, [[15, 26, 0], [38, 128, 179]]), "\(read)")
    }

    /// What `cacheDisplay` draws as if it were not blended, and a filter
    /// over a column's vibrant rows, are named, so that the capture stands
    /// for no scenario; a blend mode it draws is not.
    func testAMacCaptureNamesABlendModeAndAFilterItDoesNotDraw() {
        func undrawn(_ view: some View) -> [String] {
            let canvas = canvas(view)
            defer { canvas.close() }
            return canvas.undrawn
        }
        for (mode, name) in [(BlendMode.hue, "hue"), (.saturation, "saturation"), (.color, "color"), (.luminosity, "luminosity")] {
            XCTAssertEqual(undrawn(subject.blendMode(mode)), ["a `.blendMode(.\(name))`"])
        }
        for mode in [BlendMode.multiply, .screen, .overlay, .plusLighter] { XCTAssertEqual(undrawn(subject.blendMode(mode)), []) }
        // Its sidebar's glass holds a `color` blend of the system's own.
        XCTAssertEqual(undrawn(NavigationSplitView { List { Text(verbatim: "Row") } } detail: { Color.white }), [])
        XCTAssertEqual(undrawn(NavigationSplitView { List { Text(verbatim: "Row") }.saturation(0.2) } detail: { Color.white }),
                       ["a filter (`.saturation`, `.blur` and their kind) over a sidebar's or an inspector's rows"])
    }
}
