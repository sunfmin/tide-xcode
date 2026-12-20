import QuartzCore

/// Where SwiftUI draws pictures and words, each in layers of classes of
/// their own, which no shape and no fill shares (macOS 27.2, iOS 27.2), and
/// the fills drawn in other layers.
/// Accessibility says nothing of them: a button's label reads the same over
/// a picture as over its words.
struct Drawings {
    /// Each `Canvas`, each image, a symbol among them, and each live map.
    var pictures: [CGRect] = []
    /// Each text, all its lines one.
    var texts: [Words] = []
    /// The part shown of each of `texts`.
    var words: [CGRect] { texts.map(\.shown) }
    /// Those of `words` more than half of which lies under what SwiftUI
    /// draws opaque after them (`Covering`).
    var covered: [CGRect] = []
    /// Those of `words` what does not scroll with them hides any of
    /// (`Covering.behind`): a bar the app insets, on its ground.
    var behind: [Covering.Behind] = []
    /// Each layer that draws a color or contents of its own and is neither a
    /// picture nor words: a `.borderedProminent` button's bezel on the Mac,
    /// its fill on iOS. A transparent button (`Color.clear`) draws none.
    var fills: [Fill] = []
    /// Each fill SwiftUI draws of a view's shape (a `RoundedRectangle`'s
    /// `.fill`, a `Circle`'s, a path's of the app's own `Shape`): a plain
    /// button's label, a tray's cell, a chart's bar, a jar filled to its
    /// level. None is a button style's bezel, which SwiftUI draws in
    /// a layer of the same kind (`isBezel`).
    var shapes: [CGRect] = []
    /// Each button style's bezel on the Mac (`isDoubled`); none is read on
    /// iOS.
    var bezels: [Bezel] = []
    /// Each two of `texts` drawn over each other (`overlap`), the one drawn
    /// first first: labels an app positions round a
    /// wheel crowding at a large text size (a QA trial of 0.1.171, iPhone at
    /// accessibility3). Their words are read (`Words.said`).
    var overlaps: [Overlap] = []

    /// A text drawn: the part of its box in view, the box whole, which the
    /// window's edge or a scroll view's may cut, and the lines it is drawn
    /// in, top to bottom, each as `DrawnFonts.lines` reads it: none where it
    /// is too low for two; and the box of the outermost scroll view it is
    /// in, nil in none.
    struct Words: Equatable {
        var shown: CGRect
        var whole: CGRect
        var lines: [String] = []
        var scroll: CGRect?
        /// Its words, read only where it is one of `overlaps`.
        var said: String? = nil
    }

    /// Two of `texts`, `first` drawn before `second`.
    struct Overlap: Equatable {
        var first: Words
        var second: Words
    }

    /// Whether `a` and `b` are drawn over each other: the parts shown meet
    /// by more than a point each way, both scroll with the same view, and
    /// they are not one box, as one text drawn twice (a shadow) is.
    static func overlap(_ a: Words, _ b: Words) -> Bool {
        let met = a.shown.intersection(b.shown)
        let one = abs(a.shown.minX - b.shown.minX) <= 0.5 && abs(a.shown.minY - b.shown.minY) <= 0.5
            && abs(a.shown.maxX - b.shown.maxX) <= 0.5 && abs(a.shown.maxY - b.shown.maxY) <= 0.5
        return !met.isNull && met.width > 1 && met.height > 1 && a.scroll == b.scroll && !one
    }

    /// A fill, and how many of `pictures` are drawn before it, under it.
    struct Fill {
        var frame: CGRect
        var over: Int
    }

    /// A button style's bezel, and whether it hides what it stands on: a
    /// `.borderedProminent` one's color is opaque or three quarters so, a
    /// `.bordered` one's a twentieth (macOS 27.2).
    struct Bezel {
        var frame: CGRect
        var opaque: Bool
    }

    private static let pictureLayers: Set<String> = ["RBDrawingLayer", "ImageLayer", "VKMapView"]
    private static let wordLayers: Set<String> = ["CGDrawingLayer"]

    /// These, then `later`'s, drawn over them.
    func then(_ later: Drawings) -> Drawings {
        Drawings(pictures: pictures + later.pictures, texts: texts + later.texts, covered: covered + later.covered,
                 behind: behind + later.behind,
                 fills: fills + later.fills.map { Fill(frame: $0.frame, over: $0.over + pictures.count) },
                 shapes: shapes + later.shapes, bezels: bezels + later.bezels,
                 overlaps: overlaps + later.overlaps)
    }

    /// Whether `layer` is one SwiftUI draws words in.
    static func drawsWords(_ layer: CALayer) -> Bool { wordLayers.contains(String(describing: type(of: layer))) }

    /// Whether `layer` is a fill of SwiftUI's own: a plain `CALayer` it
    /// colors, none of AppKit's or UIKit's views.
    private static func isShape(_ layer: CALayer) -> Bool {
        type(of: layer) == CALayer.self && layer.backgroundColor != nil && isSwiftUIs(layer)
    }

    /// Whether `layer` is a path SwiftUI fills or strokes, a `Shape` of the
    /// app's own (a jar's outline, a chart's mark), which it draws in a
    /// layer of its own kind holding a `CAShapeLayer`, with neither a
    /// background color nor contents (macOS 27.2): a 2026-12-19 QA trial
    /// read the fullest of a season's jars, each filled with the accent to
    /// its litres, as prominent actions.
    private static func isPath(_ layer: CALayer) -> Bool {
        String(describing: type(of: layer)) == "ColorShapeLayer" && isSwiftUIs(layer)
    }

    /// Whether SwiftUI draws `layer` itself, for a view of the app's.
    static func isSwiftUIs(_ layer: CALayer) -> Bool {
        layer.delegate.map { String(describing: type(of: $0)) } == "_SwiftUILayerDelegate"
    }

    /// Whether the fill `layer` is the bezel of a button style
    /// (`.borderedProminent`, the default action), as SwiftUI draws it
    /// (macOS 27.2, iOS 27.2) and draws no shape of a label: on the Mac
    /// doubled (`isDoubled`); on iOS the one layer inside a clear one of its
    /// frame.
    private static func isBezel(_ layer: CALayer) -> Bool {
        guard let parent = layer.superlayer else { return false }
        return isDoubled(layer) || parent.sublayers?.count == 1 && parent.backgroundColor == nil && parent.contents == nil
            && parent.bounds.size == layer.frame.size && layer.frame.origin == .zero && isSwiftUIs(parent)
    }

    /// Whether a layer of the frame and the color of `layer`, more or less
    /// translucent, is next to it, as SwiftUI draws a Mac's bezel.
    private static func isDoubled(_ layer: CALayer) -> Bool {
        guard let siblings = layer.superlayer?.sublayers, let at = siblings.firstIndex(where: { $0 === layer }) else { return false }
        func doubles(_ other: CALayer) -> Bool {
            guard isShape(other), other.frame == layer.frame,
                  let mine = layer.backgroundColor?.components, let its = other.backgroundColor?.components,
                  mine.count == its.count, mine.count >= 2 else { return false }
            return zip(mine.dropLast(), its.dropLast()).allSatisfy { abs($0 - $1) < 0.001 } && mine.last != its.last
        }
        return [at - 1, at + 1].contains { siblings.indices.contains($0) && doubles(siblings[$0]) }
    }
}

extension Drawings {
    /// The height under which a text has one line: two of the smallest text
    /// style, 11 pt, take 26.
    private static let twoLines: CGFloat = 24

    /// The part of each shown in the layer `root`, as `inScene` places a
    /// rect of its points, but of those under a layer of `covered`.
    @MainActor
    init(under root: CALayer, besides covered: [CALayer] = [], inScene: (CGRect) -> CGRect = { $0 }) {
        var covering = Covering(root: root)
        var drawn: [CALayer] = []
        func walk(_ layer: CALayer, clip: CGRect, in place: Covering.Place) {
            guard !layer.isHidden, layer.opacity > 0, !covered.contains(where: { $0 === layer }) else { return }
            let rect = layer.convert(layer.bounds, to: root)
            let name = String(describing: type(of: layer)), shown = rect.intersection(clip)
            let place = covering.place(of: layer, in: place)
            covering.draw(layer, shown: shown, in: place)
            if Drawings.pictureLayers.contains(name) {
                if !shown.isEmpty { pictures.append(inScene(shown)) }
                return
            }
            if Drawings.drawsWords(layer) {
                if !shown.isEmpty {
                    texts.append(Words(shown: inScene(shown), whole: inScene(rect), lines: rect.height < Drawings.twoLines ? [] : DrawnFonts.lines(of: layer),
                                       scroll: place.scroll.map(inScene)))
                    drawn.append(layer)
                }
            } else if Drawings.isPath(layer) {
                if !shown.isEmpty, !Drawings.isBezel(layer) { shapes.append(inScene(shown)) }
            } else if layer.contents != nil || layer.backgroundColor != nil, !shown.isEmpty {
                fills.append(Fill(frame: inScene(shown), over: pictures.count))
                if Drawings.isShape(layer) {
                    if Drawings.isDoubled(layer) { bezels.append(Bezel(frame: inScene(shown), opaque: (layer.backgroundColor?.alpha ?? 0) >= 0.5)) }
                    if !Drawings.isBezel(layer) { shapes.append(inScene(shown)) }
                }
            }
            let clip = layer.masksToBounds ? clip.intersection(rect) : clip
            for sublayer in layer.sublayers ?? [] { walk(sublayer, clip: clip, in: place) }
        }
        walk(root, clip: .infinite, in: Covering.Place())
        self.covered = covering.covered.map(inScene)
        self.behind = covering.behind.map { Covering.Behind(box: inScene($0.box), shown: $0.shown.map(inScene)) }
        // Words an opaque drawing hides are `covered`, a fault of their own.
        let uncovered = texts.indices.filter { !self.covered.contains(texts[$0].shown) }
        var pairs: [(Int, Int)] = []
        for (n, first) in uncovered.enumerated() {
            for second in uncovered[(n + 1)...] where Drawings.overlap(texts[first], texts[second]) {
                pairs.append((first, second))
            }
        }
        for index in Set(pairs.flatMap { [$0.0, $0.1] }) {
            texts[index].said = DrawnFonts.lines(of: drawn[index]).joined(separator: " ")
        }
        overlaps = pairs.map { Overlap(first: texts[$0.0], second: texts[$0.1]) }
    }
}
