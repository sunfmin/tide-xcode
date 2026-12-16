import QuartzCore

/// Where SwiftUI draws pictures and words, each in layers of classes of
/// their own, which no shape and no fill shares (macOS 27.2, iOS 27.2).
/// Accessibility says nothing of them: a button's label reads the same over
/// a picture as over its words.
struct Drawings {
    /// Each `Canvas`, each image, a symbol among them, and each live map.
    var pictures: [CGRect] = []
    /// Each text, all its lines one.
    var words: [CGRect] = []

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
            if Drawings.wordLayers.contains(name), !shown.isEmpty { words.append(inScene(shown)) }
            let clip = layer.masksToBounds ? clip.intersection(rect) : clip
            for sublayer in layer.sublayers ?? [] { walk(sublayer, clip: clip) }
        }
        walk(root, clip: .infinite)
    }

    init(pictures: [CGRect] = [], words: [CGRect] = []) {
        self.pictures = pictures
        self.words = words
    }
}
