import Foundation

/// A `Map` a screen draws live. Its tiles come a second or so after the
/// screen is laid out, its labels after them, and until then it draws a
/// blank or a bare grid: a capture waits for them, within a bound, and says
/// when none came (docs/adr/0056-a-live-map-is-waited-for.md).
@MainActor
enum LiveMap {
    /// The longest a capture waits, in seconds: the slowest map measured, on
    /// a busy Mac, took under 3.
    static let bound: TimeInterval = 5

    /// What MapKit draws every live map in, SwiftUI's among them; nil while
    /// nothing has loaded MapKit, as in a project with no map.
    static var view: AnyClass? { NSClassFromString("MKMapView") }

    /// Those of `children` the app draws: under a map its annotations alone.
    /// The places and streets MapKit names there, and its `Legal` link, are
    /// no elements of the app, and no fault in them is its to correct.
    static func own(_ children: [NSObject], of parent: NSObject) -> [NSObject] {
        // A marker is one element: the parts of its balloon are MapKit's.
        if let marker = NSClassFromString("MKMarkerAnnotationView"), parent.isKind(of: marker) { return [] }
        guard let view, parent.isKind(of: view) else { return children }
        return children.filter { child in
            ["MKAnnotationView", "MKAnnotationContainerView"].contains { NSClassFromString($0).map(child.isKind) == true }
        }
    }

    /// Whether `png`, a map's own picture, holds a map. One color fills 76 to
    /// 100 % of a blank or a grid, a marker over it, and 8 to 34 % of a
    /// city's map (macOS and iOS 27.2); open water reads as none.
    static func holds(_ png: Data) -> Bool {
        (Pixels(png, scale: 1)?.largestShare ?? 1) < 0.6
    }

    /// Takes `turn`s of the run loop until each of `pictures`, the maps' own,
    /// holds a map and has been the same for `still` seconds, as streets stand
    /// up to 0.4 s before their labels come, for at most `bound`. Answers
    /// whether each then holds a map.
    static func settle(within bound: TimeInterval = LiveMap.bound, still: TimeInterval = 0.6, pictures: () -> [Data], turn: () -> Void) -> Bool {
        let deadline = Date().addingTimeInterval(bound)
        var last = pictures(), since = Date()
        while Date() < deadline {
            turn()
            let now = pictures()
            if now != last {
                (last, since) = (now, Date())
            } else if Date().timeIntervalSince(since) >= still, now.allSatisfy(holds) {
                return true
            }
        }
        return last.allSatisfy(holds)
    }
}

extension Canvas {
    /// Waits for the maps the window draws live, if any; answers whether one
    /// is left without its tiles.
    func settleMaps() -> Bool {
        guard !maps.isEmpty else { return false }
        return !LiveMap.settle(pictures: { maps.compactMap(picture) }, turn: {
            // Every source and timer due, where `turn` takes one: MapKit
            // draws through many.
            RunLoop.main.run(until: Date().addingTimeInterval(0.1))
            turn()
        })
    }
}
