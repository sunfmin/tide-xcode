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
    /// its fill on iOS, its tinted glass in a bar (`tinted`). A transparent
    /// button (`Color.clear`) draws none, nor does clear glass.
    var fills: [Fill] = []
    /// Each fill SwiftUI draws of a view's shape (a `RoundedRectangle`'s
    /// `.fill`, a `Circle`'s, a path's of the app's own `Shape`): a plain
    /// button's label, a tray's cell, a chart's bar, a jar filled to its
    /// level. None is a button style's bezel, which SwiftUI draws in
    /// a layer of the same kind (`isBezel`).
    var shapes: [CGRect] = []
    /// Each button style's bezel (`isBezel`).
    var bezels: [Bezel] = []
    /// Each two of `texts` drawn over each other (`overlap`), the one drawn
    /// first first: labels an app positions round a
    /// wheel crowding at a large text size (a QA trial of 0.1.171, iPhone at
    /// accessibility3). Their words are read (`Words.said`). Two whose boxes
    /// meet are judged by their ink (`Words.ink`): the box a 96 pt number is
    /// drawn in reaches past its digits, on iOS under the word stacked under
    /// it, its ink 30 pt above the word's (takt's readout, a QA trial of
    /// 0.1.172, iPad).
    var overlaps: [Overlap] = []
    /// Each of `texts` a line of which a later drawing hides part of, half
    /// of the text or less, and that drawing's box (`Covering.under`).
    var under: [(words: Words, cover: CGRect)] = []
    /// Where iOS blurs what a scroll view runs under the status bar, with no
    /// bar of the app's there (`isEdge`): 62 points on an iPhone, 32 on an
    /// iPad (iOS 27.2). None is found where a bar of the app's is.
    var edges: [CGRect] = []

    /// A text drawn: the part of its box in view, the box whole, which the
    /// window's edge or a scroll view's may cut, and the lines it is drawn
    /// in, top to bottom, each as `DrawnFonts.lines` reads it: none where it
    /// is too low for two; and the box of the outermost scroll view it is
    /// in, nil in none.
    struct Words {
        var shown: CGRect
        var whole: CGRect
        var lines: [String] = []
        var scroll: CGRect?
        /// Its words, read only where it is one of `overlaps` or `under`, or
        /// its box is of another's size, as a text drawn twice is.
        var said: String? = nil
        /// The part of `shown` its glyphs are drawn in: its box reaches past
        /// them, over what is drawn beside them, 6 pt under 29 pt Arabic's.
        /// Null, which meets nothing, where it draws none, as a blank text
        /// does; nil where it is not told.
        var ink: CGRect? = nil
        /// The edge of the window, `left`, `right`, `top` or `bottom`, past
        /// which a view that clips it (`.clipped()`, a scroll view) cuts its
        /// glyphs in a direction no scroll view between them scrolls: words
        /// placed beside a mark that run out of the room beside an inspector
        /// (Hinaki's river, a QA trial of 0.1.175, iPad at accessibility3).
        /// Nil where none does: a row scrolled under a bar, a page of a
        /// sideways row past the window's edge, scroll into view.
        var cut: String? = nil
        /// Where each of `lines` lies, `whole` shared evenly among them: none
        /// where no line is told.
        var rows: [CGRect] {
            let height = whole.height / CGFloat(max(lines.count, 1))
            return lines.indices.map { CGRect(x: whole.minX, y: whole.minY + CGFloat($0) * height, width: whole.width, height: height) }
        }
    }

    /// `rect` with no bound along the axes `x` and `y` say.
    private static func opened(_ rect: CGRect, x: Bool, y: Bool) -> CGRect {
        guard !rect.isNull else { return rect }
        let all = CGRect.infinite
        return CGRect(x: x ? all.minX : rect.minX, y: y ? all.minY : rect.minY,
                      width: x ? all.width : rect.width, height: y ? all.height : rect.height)
    }

    /// The edge of the window `ink`, drawn in a layer of `root`, runs more
    /// than a point past `edge`, in `root`'s points, at: the window's, as
    /// `inScene` places them; nil where it runs past none, or lies wholly
    /// outside.
    static func cut(_ ink: CGRect, by edge: CGRect, inScene: (CGRect) -> CGRect) -> String? {
        let kept = ink.intersection(edge)
        guard !kept.isNull, !kept.isEmpty, kept != ink else { return nil }
        let (whole, shown) = (inScene(ink), inScene(kept))
        return whole.maxX > shown.maxX + 1 ? "right" : whole.minX < shown.minX - 1 ? "left"
            : whole.maxY > shown.maxY + 1 ? "bottom" : whole.minY < shown.minY - 1 ? "top" : nil
    }

    /// Two of `texts`, `first` drawn before `second`.
    struct Overlap {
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

    /// A fill, how many of `pictures` are drawn before it, under it, and
    /// whether it hides what it is drawn over, as `Bezel` has it; contents,
    /// whose color no layer tells, are taken to.
    struct Fill {
        var frame: CGRect
        var over: Int
        var opaque: Bool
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
                 fills: fills + later.fills.map { Fill(frame: $0.frame, over: $0.over + pictures.count, opaque: $0.opaque) },
                 shapes: shapes + later.shapes, bezels: bezels + later.bezels,
                 overlaps: overlaps + later.overlaps, under: under + later.under, edges: edges + later.edges)
    }

    /// Whether `layer` is one SwiftUI draws words in.
    static func drawsWords(_ layer: CALayer) -> Bool { wordLayers.contains(String(describing: type(of: layer))) }

    /// Those of the layers `drawn`, each with its frame, that a text framed
    /// `frame`, joining `count` texts, has a `TextRenderer` draw its words
    /// in, and, of one text, the box of them:
    /// SwiftUI draws such a text in a layer of the kind a `Canvas` has (macOS
    /// 27.3), told from a picture as it sets words and draws nothing else.
    /// The frame is no such box: it takes in the renderer's `displayPadding`,
    /// and the lines beside it there, so the layers nearest its middle are
    /// the text's. None of a text the system draws, and of a picture.
    @MainActor
    static func rendered(in frame: CGRect, joining count: Int, of drawn: [(frame: CGRect, layer: CALayer)]) -> (layers: [CALayer], box: CGRect?) {
        func aside(_ box: CGRect) -> CGFloat { hypot(box.midX - frame.midX, box.midY - frame.midY) }
        let own = drawn.filter { isRendered($0.layer) && !Evidence.own([$0.frame], in: frame).isEmpty && DrawnFonts.setsWordsAlone($0.layer) }
            .sorted { aside($0.frame) < aside($1.frame) }.prefix(count)
        return (own.map(\.layer), count == 1 ? own.first?.frame : nil)
    }

    /// Whether RenderBox draws `layer`: a `Canvas`, or a `TextRenderer`'s text.
    static func isRendered(_ layer: CALayer) -> Bool { String(describing: type(of: layer)) == "RBDrawingLayer" }

    /// Draws `layer` into `context`: RenderBox's draws itself only as it
    /// renders, any other of words as it is asked to draw.
    static func draw(_ layer: CALayer, in context: CGContext) {
        if isRendered(layer) { layer.render(in: context) } else { layer.draw(in: context) }
    }

    /// Where a button framed `frame` draws its label's one symbol, of the
    /// layers `drawn`, each with its frame: the one in it that draws a
    /// symbol (`drawsSymbol`), every other a ground it stands on or a ring
    /// round it. Nil where it draws none, two, words, a picture or a shape
    /// beside or under it.
    @MainActor
    static func symbol(in frame: CGRect, of drawn: [(frame: CGRect, layer: CALayer)]) -> CGRect? {
        let own = drawn.filter { frame.insetBy(dx: -1, dy: -1).contains($0.frame) && !$0.frame.isEmpty }
        let symbols = own.filter { drawsSymbol($0.layer) }
        guard symbols.count == 1, let symbol = symbols.first?.frame else { return nil }
        return own.allSatisfy { drawsSymbol($0.layer) || $0.frame.contains(symbol) && !pictureLayers.union(wordLayers).contains(String(describing: type(of: $0.layer))) } ? symbol : nil
    }

    /// Whether `layer` is the blur of a scroll view's edge effect: UIKit
    /// keeps the effect's view at the edge at rest too, and makes it clear
    /// where the app hides it (`.scrollEdgeEffectHidden()`) (iOS 27.2).
    private static func isEdge(_ layer: CALayer) -> Bool {
        layer.name == "Pocket" && layer.superlayer?.superlayer?.delegate.map { String(describing: type(of: $0)) } == "ScrollEdgeEffectView"
    }

    /// Whether `layer` draws an SF Symbol, in one of three ways by its size,
    /// weight and rendering (macOS 27.3): a mask it tints, where an image has its
    /// own colors; a filled path that keeps clear of its layer's edges, where a
    /// shape of the app's fills the frame it is given; or, in several colors,
    /// a layer of the kind words are drawn in, setting no font.
    @MainActor
    private static func drawsSymbol(_ layer: CALayer) -> Bool {
        switch String(describing: type(of: layer)) {
        case "ImageLayer":
            // Read by selector: QuartzCore does not declare it.
            return layer.responds(to: NSSelectorFromString("contentsMultiplyColor")) && layer.value(forKey: "contentsMultiplyColor") != nil
        case "ColorShapeLayer":
            guard let shape = layer.sublayers?.first as? CAShapeLayer, shape.strokeColor == nil, let path = shape.path else { return false }
            let ink = path.boundingBoxOfPath, box = shape.bounds
            return box.insetBy(dx: -0.5, dy: -0.5).contains(ink) && [ink.minX - box.minX, box.maxX - ink.maxX].contains { $0 > 0.05 }
        case "CGDrawingLayer":
            return DrawnFonts.of(layer, blanks: true).isEmpty
        default: return false
        }
    }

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

    /// The glass `layer` tints: a bar draws all its buttons' glass in layers
    /// they share, and the tint of a `.borderedProminent` one in a gradient's,
    /// which hides the shapes of the others (iOS 27.2, macOS 27.3).
    private static func tinted(by layer: CALayer) -> [CALayer] {
        func named(_ object: Any?, _ name: String) -> Bool { object.map { String(describing: type(of: $0)) == name } == true }
        // Read by selector: QuartzCore declares neither class.
        guard named(layer, "CASDFLayer"), layer.responds(to: NSSelectorFromString("effect")),
              named(layer.value(forKey: "effect"), "CASDFGradientEffect") else { return [] }
        func shapes(in layer: CALayer) -> [CALayer] {
            (layer.sublayers ?? []).filter { !$0.isHidden && $0.opacity > 0 }.flatMap { named($0, "CASDFElementLayer") ? [$0] : shapes(in: $0) }
        }
        return shapes(in: layer)
    }

    /// Whether `layer` is the white shape a Mac toolbar's glass is cut by,
    /// beside the portal that shows the button in it (macOS 27.3): nothing
    /// of it is drawn.
    private static func cutsGlass(_ layer: CALayer) -> Bool {
        guard isShape(layer), let siblings = layer.superlayer?.sublayers, siblings.count == 2, siblings[0] === layer else { return false }
        return siblings[1].sublayers?.map { String(describing: type(of: $0)) } == ["CAPortalLayer"]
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

    /// The box, in `layer`'s points, of what it draws: its glyphs' ink; nil
    /// where it draws nothing.
    @MainActor
    static func ink(of layer: CALayer) -> CGRect? {
        let box = inked(layer).reduce(CGRect.null) { $0.union(CGRect(origin: $1, size: .zero)) }
        return box.isNull ? nil : box.insetBy(dx: -0.25, dy: -0.25)
    }

    /// The points of `layer` it draws, in its own points: the middle of each
    /// pixel it inks, drawn at 2 pixels a point.
    @MainActor
    static func inked(_ layer: CALayer) -> [CGPoint] {
        let scale: CGFloat = 2, box = layer.bounds
        let width = Int((box.width * scale).rounded(.up)), height = Int((box.height * scale).rounded(.up))
        guard width > 0, height > 0,
              let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
                                      space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue),
              let data = context.data else { return [] }
        context.scaleBy(x: scale, y: scale)
        context.translateBy(x: -box.minX, y: -box.minY)
        draw(layer, in: context)
        var points: [CGPoint] = []
        for row in 0..<height {
            for column in 0..<width where data.load(fromByteOffset: row * context.bytesPerRow + column * 4 + 3, as: UInt8.self) > 0 {
                // A bitmap's first row in memory is its top, the context's greatest y.
                points.append(CGPoint(x: box.minX + (CGFloat(column) + 0.5) / scale, y: box.minY + (CGFloat(height - 1 - row) + 0.5) / scale))
            }
        }
        return points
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
    /// rect of its points, but of those under a layer of `covered`. The
    /// layers `rendered` draw words, though of a picture's kind (`rendered`).
    @MainActor
    init(under root: CALayer, besides covered: [CALayer] = [], rendered: [CALayer] = [], inScene: (CGRect) -> CGRect = { $0 }) {
        var covering = Covering(root: root, rendered: rendered)
        var drawn: [CALayer] = []
        // `edge` is what `clip` bounds along the axes no scroll view on the
        // way scrolls: a text past it is cut (`Words.cut`).
        func walk(_ layer: CALayer, clip: CGRect, edge: CGRect, in place: Covering.Place) {
            guard !layer.isHidden, layer.opacity > 0, !covered.contains(where: { $0 === layer }) else { return }
            let rect = layer.convert(layer.bounds, to: root)
            let name = String(describing: type(of: layer)), shown = rect.intersection(clip)
            let place = covering.place(of: layer, in: place)
            covering.draw(layer, shown: shown, in: place)
            let isRendered = rendered.contains { $0 === layer }
            if Drawings.pictureLayers.contains(name), !isRendered {
                if !shown.isEmpty { pictures.append(inScene(shown)) }
                return
            }
            if isRendered || Drawings.drawsWords(layer) {
                if !shown.isEmpty {
                    let ink = Drawings.ink(of: layer).map { layer.convert($0, to: root) }
                    let cut = edge.contains(rect) ? nil : ink.flatMap { Drawings.cut($0, by: edge, inScene: inScene) }
                    texts.append(Words(shown: inScene(shown), whole: inScene(rect), lines: rect.height < Drawings.twoLines ? [] : DrawnFonts.lines(of: layer),
                                       scroll: place.scroll.map(inScene), ink: ink.map { inScene($0).intersection(inScene(shown)) } ?? .null, cut: cut))
                    drawn.append(layer)
                }
                if isRendered { return }
            } else if Drawings.isPath(layer) {
                if !shown.isEmpty, !Drawings.isBezel(layer) { shapes.append(inScene(shown)) }
            } else if layer.contents != nil || layer.backgroundColor != nil, !shown.isEmpty, !Drawings.cutsGlass(layer) {
                let opaque = (layer.backgroundColor?.alpha ?? 0) >= 0.5
                fills.append(Fill(frame: inScene(shown), over: pictures.count, opaque: opaque || layer.contents != nil))
                if Drawings.isShape(layer) {
                    if Drawings.isBezel(layer) {
                        bezels.append(Bezel(frame: inScene(shown), opaque: opaque))
                    } else { shapes.append(inScene(shown)) }
                }
            }
            if Drawings.isEdge(layer), !shown.isEmpty { edges.append(inScene(shown)) }
            for glass in Drawings.tinted(by: layer) {
                let shown = glass.convert(glass.bounds, to: root).intersection(clip)
                if !shown.isEmpty { fills.append(Fill(frame: inScene(shown), over: pictures.count, opaque: true)) }
            }
            let clip = layer.masksToBounds ? clip.intersection(rect) : clip
            var edge = layer.masksToBounds ? edge.intersection(rect) : edge
            if let scrolls = Covering.scrolls(layer) { edge = Drawings.opened(edge, x: scrolls.x, y: scrolls.y) }
            for sublayer in layer.sublayers ?? [] { walk(sublayer, clip: clip, edge: edge, in: place) }
        }
        walk(root, clip: .infinite, edge: .infinite, in: Covering.Place())
        self.covered = covering.covered.map(inScene)
        self.behind = covering.behind.map { Covering.Behind(box: inScene($0.box), shown: $0.shown.map(inScene)) }
        // Words an opaque drawing hides are `covered`, a fault of their own.
        let uncovered = texts.indices.filter { !self.covered.contains(texts[$0].shown) }
        func said(_ index: Int) -> Words {
            if texts[index].said == nil { texts[index].said = DrawnFonts.lines(of: drawn[index]).joined(separator: " ") }
            return texts[index]
        }
        func inked(_ index: Int) -> Words {
            var words = texts[index]
            words.shown = words.ink ?? words.shown
            return words
        }
        let sizes = Dictionary(grouping: texts.indices) { [texts[$0].whole.width, texts[$0].whole.height].map { ($0 * 2).rounded() } }
        for twins in sizes.values where twins.count > 1 { twins.forEach { _ = said($0) } }
        under = covering.under.map { (said($0.words), inScene($0.cover)) }
        for (n, first) in uncovered.enumerated() {
            for second in uncovered[(n + 1)...] where Drawings.overlap(texts[first], texts[second]) && Drawings.overlap(inked(first), inked(second)) {
                overlaps.append(Overlap(first: said(first), second: said(second)))
            }
        }
    }
}
