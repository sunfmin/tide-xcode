#if os(macOS)
import AppKit
import Metal
import QuartzCore

/// The layers SwiftUI filters: `.colorMultiply`, `.saturation`, `.blur` and
/// their kind.
///
/// SwiftUI gives such a modifier to its view's layer as a filter, which the
/// window server applies and `cacheDisplay` leaves out: a drawing at dusk
/// was captured by day. (A `.blendMode` is a compositing filter, which
/// `cacheDisplay` draws; a text's `.colorMultiply` is in its own color.)
/// Core Animation's own renderer applies the filter here, so no filter's
/// arithmetic is written down.
@MainActor
enum Filters {
    /// The filters SwiftUI's modifiers become (macOS 27.3); several color
    /// modifiers on one view are one `colorMatrix`.
    private static let drawn: Set = ["multiplyColor", "colorSaturate", "colorBrightness", "colorContrast", "colorHueRotate", "colorMonochrome",
                                     "colorInvert", "colorMatrix", "luminanceToAlpha", "gaussianBlur"]

    /// The blend modes `cacheDisplay` draws as none (macOS 27.3), by the
    /// compositing filter each becomes.
    private static let unblended = ["hueBlendMode": "hue", "saturationBlendMode": "saturation", "colorBlendMode": "color", "luminosityBlendMode": "luminosity"]

    /// Each thing `views` show composited in a way no capture draws, named once.
    static func undrawn(in views: [NSView]) -> [String] {
        var names: [String] = []
        func walk(_ layer: CALayer) {
            guard !layer.isHidden, layer.opacity > 0, !isSystems(layer) else { return }
            if let mode = (layer.compositingFilter as? String).flatMap({ unblended[$0] }) { names.append("a `.blendMode(.\(mode))`") }
            if isFiltered(layer), holdsVibrancy(layer) { names.append("a filter (`.saturation`, `.blur` and their kind) over a sidebar's or an inspector's rows") }
            layer.sublayers?.forEach(walk)
        }
        views.compactMap(\.layer).forEach(walk)
        return names.enumerated().filter { names.firstIndex(of: $1) == $0 }.map(\.element)
    }

    /// Runs `body`, which draws `views` at `scale`, with a picture of each
    /// filtered layer, filtered, in the layer's place, then gives the layers
    /// back as they were.
    static func drawn(in views: [NSView], scale: Double, _ body: () throws -> Void) throws {
        var replaced: [(layer: CALayer, picture: CALayer)] = []
        defer {
            still { for (layer, picture) in replaced { picture.removeFromSuperlayer(); layer.isHidden = false } }
        }
        // What a filtered layer holds first: its picture holds theirs.
        func replace(_ layer: CALayer, in root: CALayer) throws {
            guard !layer.isHidden, layer.opacity > 0, !isSystems(layer) else { return }
            for sublayer in layer.sublayers ?? [] { try replace(sublayer, in: root) }
            guard isFiltered(layer), !holdsVibrancy(layer), let picture = try picture(of: layer, in: root, scale: scale) else { return }
            still {
                layer.superlayer?.insertSublayer(picture, above: layer)
                layer.isHidden = true
            }
            replaced.append((layer, picture))
        }
        for root in views.compactMap(\.layer) { try replace(root, in: root) }
        try body()
    }

    /// Whether `layer` is glass's or a scroll pocket's, with effects of the
    /// system's own: `Vibrancy` and `ScrollPocket` draw those.
    private static func isSystems(_ layer: CALayer) -> Bool {
        ["CABackdropLayer", "CAChameleonLayer"].contains(String(describing: type(of: layer))) || isPocket(layer)
    }

    private static func isPocket(_ layer: CALayer) -> Bool { layer.delegate.map { String(describing: type(of: $0)) } == "NSScrollPocket" }

    /// The scroll pockets `layer` holds.
    private static func pockets(in layer: CALayer) -> [CALayer] { isPocket(layer) ? [layer] : (layer.sublayers ?? []).flatMap(pockets) }

    private static func isFiltered(_ layer: CALayer) -> Bool {
        guard let filters = layer.filters, !filters.isEmpty else { return false }
        return filters.allSatisfy { (($0 as? NSObject)?.value(forKey: "name") as? String).map(drawn.contains) == true }
    }

    /// Whether `layer` holds one `Vibrancy` paints, a mask of no color of its
    /// own yet for a filter to change.
    private static func holdsVibrancy(_ layer: CALayer) -> Bool {
        ([layer.compositingFilter] + (layer.filters ?? [])).contains { Vibrancy.matrix(of: $0) != nil } || (layer.sublayers ?? []).contains(where: holdsVibrancy)
    }

    private static func still(_ change: () -> Void) {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        change()
        CATransaction.commit()
    }

    /// A layer that draws `layer` filtered where `layer` is, composited as
    /// it is; nil where none of it is in `root`.
    private static func picture(of layer: CALayer, in root: CALayer, scale: Double) throws -> CALayer? {
        // A blur takes in what lies three radii away, and spreads what it
        // draws as far, but for an opaque one, which ends at its edges.
        let blurs = (layer.filters ?? []).compactMap { $0 as? NSObject }.filter { $0.value(forKey: "name") as? String == "gaussianBlur" }
        let reach = 3 * blurs.compactMap { $0.value(forKey: "inputRadius") as? Double }.reduce(0, +)
        let spread = blurs.contains { $0.value(forKey: "inputNormalizeEdges") as? Bool == true } ? 0 : reach
        let seen = layer.convert(root.bounds, from: root).insetBy(dx: -reach, dy: -reach)
        let drawn = extent(of: layer).insetBy(dx: -spread, dy: -spread).intersection(seen)
        guard !drawn.isEmpty else { return nil }
        // On the capture's own pixels, so that no text is drawn between two.
        let onPixels = layer.convert(drawn, to: root).applying(CGAffineTransform(scaleX: scale, y: scale)).integral
        let area = layer.convert(onPixels.applying(CGAffineTransform(scaleX: 1 / scale, y: 1 / scale)), from: root)
        let image = try filtered(own(layer, in: area, scale: scale), by: layer.filters, scale: scale)
        let place = CALayer(), picture = CALayer()
        place.bounds = layer.bounds
        place.anchorPoint = layer.anchorPoint
        place.position = layer.position
        place.zPosition = layer.zPosition
        place.transform = layer.transform
        place.opacity = layer.opacity
        place.compositingFilter = layer.compositingFilter
        place.isGeometryFlipped = layer.isGeometryFlipped
        picture.frame = area
        picture.contents = image
        place.addSublayer(picture)
        return place
    }

    /// Where `layer` and all it holds draw, in its points.
    private static func extent(of layer: CALayer) -> CGRect {
        guard !layer.masksToBounds else { return layer.bounds }
        var extent = layer.bounds
        if layer.shadowOpacity > 0 {
            extent = extent.union(extent.offsetBy(dx: layer.shadowOffset.width, dy: layer.shadowOffset.height).insetBy(dx: -3 * layer.shadowRadius, dy: -3 * layer.shadowRadius))
        }
        for sublayer in layer.sublayers ?? [] where !sublayer.isHidden { extent = extent.union(layer.convert(Self.extent(of: sublayer), from: sublayer)) }
        return extent
    }

    /// `area` of `layer`, unfiltered and opaque, as `cacheDisplay` draws it,
    /// but for its scroll pockets, which `ScrollPocket` draws over the
    /// capture: a column's holds a gradient that blends with its backdrop
    /// alone, and `render` lays it over all drawn so far, erasing it (macOS 27.3).
    private static func own(_ layer: CALayer, in area: CGRect, scale: Double) throws -> CGImage {
        let width = Int((area.width * scale).rounded()), height = Int((area.height * scale).rounded())
        // Of the area's size in points, so that a shadow, which no transform
        // of a context scales, is offset and blurred at `scale`.
        guard let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: width, pixelsHigh: height, bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                            colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)?.retagging(with: .sRGB) else { throw HostError.refused("no bitmap of a filtered layer's \(area.size) at \(scale)x") }
        bitmap.size = area.size
        let context = NSGraphicsContext(bitmapImageRep: bitmap)!.cgContext
        context.translateBy(x: -area.minX, y: -area.minY)
        let opacity = layer.opacity
        still { layer.opacity = 1 }
        Vibrancy.hiding(pockets(in: layer)) { layer.render(in: context) }
        still { layer.opacity = opacity }
        return context.makeImage()!
    }

    private static let space = CGColorSpace(name: CGColorSpace.sRGB)!
    private static let queue = MTLCreateSystemDefaultDevice()?.makeCommandQueue()

    /// `image`, a layer's at `scale`, as Core Animation draws it filtered.
    private static func filtered(_ image: CGImage, by filters: [Any]?, scale: Double) throws -> CGImage {
        let width = image.width, height = image.height
        let texture = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .bgra8Unorm, width: width, height: height, mipmapped: false)
        texture.usage = [.renderTarget, .shaderRead]
        texture.storageMode = .shared
        // The largest texture every Mac's Metal makes.
        guard max(width, height) <= 16384, let queue, let target = queue.device.makeTexture(descriptor: texture), let commands = queue.makeCommandBuffer(),
              let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4, space: space,
                                      bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue)
        else { throw HostError.refused("no Metal texture of \(width)x\(height) pixels to draw a filtered view in") }
        let renderer = CARenderer(mtlTexture: target, options: [kCARendererColorSpace: space, kCARendererMetalCommandQueue: queue])
        let root = CALayer(), layer = CALayer()
        still {
            root.frame = CGRect(x: 0, y: 0, width: width, height: height)
            root.isGeometryFlipped = true
            // In points, as a blur's radius is.
            root.sublayerTransform = CATransform3DMakeScale(scale, scale, 1)
            root.anchorPoint = .zero
            root.position = .zero
            layer.bounds = CGRect(x: 0, y: 0, width: Double(width) / scale, height: Double(height) / scale)
            layer.anchorPoint = .zero
            layer.contents = image
            layer.filters = filters
            root.addSublayer(layer)
            renderer.layer = root
            renderer.bounds = root.bounds
        }
        CATransaction.flush()
        renderer.beginFrame(atTime: CACurrentMediaTime(), timeStamp: nil)
        renderer.addUpdate(renderer.bounds)
        renderer.render()
        renderer.endFrame()
        // Committed after the renderer's own on the queue: done once it is.
        commands.commit()
        commands.waitUntilCompleted()
        target.getBytes(context.data!, bytesPerRow: width * 4, from: MTLRegionMake2D(0, 0, width, height), mipmapLevel: 0)
        return context.makeImage()!
    }
}
#endif
