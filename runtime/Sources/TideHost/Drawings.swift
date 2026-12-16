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
    var words: [CGRect] = []
    /// Each layer that draws a color or contents of its own and is neither a
    /// picture nor words: a `.borderedProminent` button's bezel on the Mac,
    /// its fill on iOS. A transparent button (`Color.clear`) draws none.
    var fills: [Fill] = []

    /// A fill, and how many of `pictures` are drawn before it, under it.
    struct Fill {
        var frame: CGRect
        var over: Int
    }

    private static let pictureLayers: Set<String> = ["RBDrawingLayer", "ImageLayer", "VKMapView"]
    private static let wordLayers: Set<String> = ["CGDrawingLayer"]

    /// The part of each shown in the layer `root`, as `inScene` places a
    /// rect of its points, but of those under a layer of `covered`.
    @MainActor
    init(under root: CALayer, besides covered: [CALayer] = [], inScene: (CGRect) -> CGRect = { $0 }) {
        func walk(_ layer: CALayer, clip: CGRect) {
            guard !layer.isHidden, layer.opacity > 0, !covered.contains(where: { $0 === layer }) else { return }
            let rect = layer.convert(layer.bounds, to: root)
            let name = String(describing: type(of: layer)), shown = rect.intersection(clip)
            if Drawings.pictureLayers.contains(name) {
                if !shown.isEmpty { pictures.append(inScene(shown)) }
                return
            }
            if Drawings.wordLayers.contains(name) {
                if !shown.isEmpty { words.append(inScene(shown)) }
            } else if layer.contents != nil || layer.backgroundColor != nil, !shown.isEmpty {
                fills.append(Fill(frame: inScene(shown), over: pictures.count))
            }
            let clip = layer.masksToBounds ? clip.intersection(rect) : clip
            for sublayer in layer.sublayers ?? [] { walk(sublayer, clip: clip) }
        }
        walk(root, clip: .infinite)
    }

    init(pictures: [CGRect] = [], words: [CGRect] = [], fills: [Fill] = []) {
        self.pictures = pictures
        self.words = words
        self.fills = fills
    }

    /// These, then `later`'s, drawn over them.
    func then(_ later: Drawings) -> Drawings {
        Drawings(pictures: pictures + later.pictures, words: words + later.words,
                 fills: fills + later.fills.map { Fill(frame: $0.frame, over: $0.over + pictures.count) })
    }
}
