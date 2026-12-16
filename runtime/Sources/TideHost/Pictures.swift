import QuartzCore

/// Where SwiftUI draws pictures: each `Canvas` and each image, a symbol
/// among them, in a layer of its own class, which no text and no fill
/// shares (macOS 27.2, iOS 27.2). Accessibility says nothing of them: a
/// button's label reads the same over a picture as over its words.
@MainActor
enum Pictures {
    private static let layers: Set<String> = ["RBDrawingLayer", "ImageLayer"]

    /// The part shown of each picture under `root`, in its points, but those
    /// under a layer of `covered`.
    static func frames(under root: CALayer, besides covered: [CALayer] = []) -> [CGRect] {
        var found: [CGRect] = []
        func walk(_ layer: CALayer, clip: CGRect) {
            guard !layer.isHidden, layer.opacity > 0, !covered.contains(where: { $0 === layer }) else { return }
            let rect = layer.convert(layer.bounds, to: root)
            if layers.contains(String(describing: type(of: layer))) {
                let shown = rect.intersection(clip)
                if !shown.isEmpty { found.append(shown) }
                return
            }
            let clip = layer.masksToBounds ? clip.intersection(rect) : clip
            for sublayer in layer.sublayers ?? [] { walk(sublayer, clip: clip) }
        }
        walk(root, clip: .infinite)
        return found
    }
}
