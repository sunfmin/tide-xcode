import QuartzCore
#if os(macOS)
import AppKit
private typealias ScrollView = NSScrollView
#else
import UIKit
private typealias ScrollView = UIScrollView
#endif

/// Which words later drawings hide, read from the layers in the order they
/// are drawn. SwiftUI draws each text and each drawing over it (a shape, a
/// color, a gradient, an image, a `Canvas`) in layers side by side, in
/// order, and each tells by itself where it is opaque (macOS 27.2, iOS
/// 27.2); the frame's pixels tell neither, as a covered word and one never
/// drawn look the same.
@MainActor
struct Covering {
    /// Where a layer stands.
    struct Place {
        /// The scroll views it is in, the outermost first.
        fileprivate var scrolls: [ObjectIdentifier] = []
        /// The box of the outermost of those, in the root's points.
        fileprivate(set) var scroll: CGRect?
        /// The words drawn before its presentation: a sheet stands over the
        /// screen that presents it by design, and hides none of it here.
        fileprivate var from = 0
        /// Whether it and all that holds it are drawn whole: not faded, nor
        /// masked, blended, filtered, a material or glass, whose layers are
        /// opaque only before the system composites them.
        fileprivate var solid = true
    }

    /// A text drawn: its box, the points of it nothing that scrolls with it
    /// yet hides, and those nothing at all yet hides.
    private struct Words {
        var layer: CALayer
        var box: CGRect
        var scrolls: [ObjectIdentifier]
        var points: Int
        var open: [CGPoint]
        var seen: [CGPoint]
    }

    /// A text partly hidden by what does not scroll with it (a bar the app
    /// insets, on its ground): its box, and the box of the points of it
    /// still shown, nil where more than half are hidden.
    struct Behind {
        var box: CGRect
        var shown: CGRect?
    }

    /// The layer whose points every box here is in.
    let root: CALayer
    private var words: [Words] = []
    /// Each layer that hides `leastHidden` or more of a line of words it
    /// scrolls with, and which words, counted in the order drawn.
    private var hiding: [(words: Int, cover: CGRect)] = []

    /// The least share of a line's ink whose loss is seen as a line hidden
    /// in part: a cover that reaches its letters' feet hides 0.066 or more
    /// of it, one that meets only a tail or two below them 0.031 or less.
    private static let leastHidden = 0.05

    init(root: CALayer) { self.root = root }

    /// The boxes of the words hidden by more than half.
    var covered: [CGRect] { words.filter(Covering.isCovered).map(\.box) }

    /// The words, none of them `covered`, a line of which a later drawing
    /// hides part of, and that drawing's box.
    var under: [(words: Int, cover: CGRect)] { hiding.filter { !Covering.isCovered(words[$0.words]) } }

    private static func isCovered(_ words: Words) -> Bool { words.open.count * 2 < words.points }

    /// The words what does not scroll with them hides any of, none of them
    /// `covered`.
    var behind: [Behind] {
        words.filter { !Covering.isCovered($0) && $0.seen.count < $0.open.count }.map { words in
            Behind(box: words.box, shown: words.seen.count * 2 < words.points ? nil
                   : words.seen.reduce(CGRect.null) { $0.union(CGRect(origin: $1, size: .zero)) }.insetBy(dx: -1, dy: -1).intersection(words.box))
        }
    }

    /// Where `layer`, held in `place`, stands.
    func place(of layer: CALayer, in place: Place) -> Place {
        var own = place
        if let scroll = layer.delegate as? ScrollView {
            own.scrolls.append(ObjectIdentifier(scroll))
            own.scroll = own.scroll ?? layer.convert(layer.bounds, to: root)
        }
        if layer.delegate.map({ String(describing: type(of: $0)) }) == "UITransitionView" { own.from = words.count }
        let name = String(describing: type(of: layer))
        if layer.opacity < 0.99 || layer.mask != nil || layer.compositingFilter != nil || layer.filters?.isEmpty == false
            || name == "CABackdropLayer" || name == "SDFLayer" || name.hasPrefix("CAHostingLayer") { own.solid = false }
        return own
    }

    /// Along which axes `layer` scrolls, if it is a scroll view's (on the
    /// Mac, or its clip view's): those its content is longer than it along,
    /// insets and all. Along another, what it draws past itself never
    /// scrolls into view, however it bounces: a vertical `ScrollView`
    /// `.clipped()` cuts what runs past its sides.
    static func scrolls(_ layer: CALayer) -> (x: Bool, y: Bool)? {
        #if os(macOS)
        guard let clip = (layer.delegate as? NSClipView) ?? (layer.delegate as? NSScrollView)?.contentView else { return nil }
        let content = clip.documentView?.frame.size ?? .zero, port = clip.bounds.size
        #else
        guard let scroll = layer.delegate as? UIScrollView else { return nil }
        let inset = scroll.adjustedContentInset, port = scroll.bounds.size
        let content = CGSize(width: scroll.contentSize.width + inset.left + inset.right, height: scroll.contentSize.height + inset.top + inset.bottom)
        #endif
        return (content.width > port.width + 0.5, content.height > port.height + 0.5)
    }

    /// Takes `layer`, `shown` of it drawn after every layer before it: words
    /// of its own, or what it hides of theirs. Words that scroll under what
    /// does not scroll with them (a row under a bar the app insets) are not
    /// `covered` by it, as a scroll shows them, but are `behind` it.
    mutating func draw(_ layer: CALayer, shown: CGRect, in place: Place) {
        guard !shown.isEmpty else { return }
        if Drawings.drawsWords(layer) {
            let points = stride(from: shown.minY + 1, to: shown.maxY, by: 2).flatMap { y in
                stride(from: shown.minX + 1, to: shown.maxX, by: 2).map { CGPoint(x: $0, y: y) }
            }
            words.append(Words(layer: layer, box: shown, scrolls: place.scrolls, points: points.count, open: points, seen: points))
            return
        }
        guard place.solid, Drawings.isSwiftUIs(layer), type(of: layer) != CALayer.self || layer.backgroundColor != nil || layer.contents != nil else { return }
        for index in words.indices.dropFirst(place.from) {
            let under = words[index].box.intersection(shown)
            guard !under.isEmpty, let opaque = Covering.opaque(layer, in: layer.convert(under, from: root)) else { continue }
            let hidden = { (point: CGPoint) in under.contains(point) && opaque(layer.convert(point, from: root)) }
            words[index].seen.removeAll(where: hidden)
            guard place.scrolls.starts(with: words[index].scrolls), words[index].open.contains(where: hidden) else { continue }
            words[index].open.removeAll(where: hidden)
            if hiddenShare(of: words[index].layer, by: hidden) >= Covering.leastHidden { hiding.append((index, shown)) }
        }
    }

    /// The share `hidden` hides of the ink of the line of `layer` it hides
    /// most of. The lines share the layer's height alike.
    private func hiddenShare(of layer: CALayer, by hidden: (CGPoint) -> Bool) -> Double {
        let lines = max(1, DrawnFonts.lines(of: layer).count), box = layer.bounds
        var (ink, lost) = ([Int](repeating: 0, count: lines), [Int](repeating: 0, count: lines))
        for point in Drawings.inked(layer) {
            let line = min(lines - 1, Int((point.y - box.minY) / box.height * CGFloat(lines)))
            ink[line] += 1
            if hidden(layer.convert(point, to: root)) { lost[line] += 1 }
        }
        return zip(lost, ink).map { $1 == 0 ? 0 : Double($0) / Double($1) }.max() ?? 0
    }

    /// Whether `layer` draws each point of its part `rect` opaque, read
    /// from that part drawn alone; nil where it cannot be drawn.
    private static func opaque(_ layer: CALayer, in rect: CGRect) -> ((CGPoint) -> Bool)? {
        let (width, height) = (Int(rect.width.rounded(.up)), Int(rect.height.rounded(.up)))
        guard width > 0, height > 0, let context = CGContext(
            data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return nil }
        context.translateBy(x: -rect.minX, y: -rect.minY)
        layer.render(in: context)
        return { point in
            // A bitmap's first row is its top, its context's origin its foot.
            let (x, y) = (Int(point.x - rect.minX), height - 1 - Int(point.y - rect.minY))
            return x >= 0 && y >= 0 && x < width && y < height && context.data!.load(fromByteOffset: (y * width + x) * 4 + 3, as: UInt8.self) >= 250
        }
    }
}
