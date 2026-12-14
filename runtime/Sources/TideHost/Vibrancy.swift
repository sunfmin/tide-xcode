#if os(macOS)
import AppKit
import QuartzCore

/// The vibrant layers of a sidebar, drawn as the window server draws them.
///
/// Such a layer's own pixels are a mask: a row's text black, its symbols
/// white, an unemphasised selection a black fill. The window server paints
/// through that mask the color its filter's matrix makes of what lies
/// under it: on a light sidebar the label's matrix takes 1 from it (black),
/// the secondary's 0.4 (grey); on a dark one they add 0.95 and 0.3; an
/// unemphasised selection's makes a tenth of a grey (macOS 27.2).
/// `cacheDisplay` draws the masks themselves, so a capture draws each layer
/// here instead, its matrix read from its filter.
@MainActor
struct Vibrancy {
    let layer: CALayer
    /// The filter's color matrix: rows red, green, blue and alpha, each of
    /// the four channels then a bias, as `CAColorMatrix`.
    let matrix: [Float]
    /// Whether the layer is composited through the filter (a selection's
    /// fill, drawn under the row) rather than filtered (text, a symbol).
    let fill: Bool
    /// Where the layer is drawn, in the frame's points, and the part of it
    /// shown: its scroll view's, within its column.
    let rect: NSRect
    let clip: NSRect
    /// The rounded rectangle a layer above it masks it to (a selection's
    /// corners), in the frame's points, if any.
    let corners: (rect: NSRect, radius: Double)?

    /// The vibrant layers under `view` (a column's content), in drawing
    /// order, framed in `frame`'s points: each clipped to the column's
    /// `shape` and to the part its scroll view shows.
    static func layers(in view: NSView, shape: NSRect, frame: NSView) -> [Vibrancy] {
        guard let root = view.layer else { return [] }
        var found: [Vibrancy] = []
        func walk(_ layer: CALayer, clip: NSRect, corners: (rect: NSRect, radius: Double)?) {
            guard !layer.isHidden, layer.opacity > 0 else { return }
            var clip = clip
            var corners = corners
            if let document = layer.delegate as? NSView, let scroll = document.enclosingScrollView, scroll.documentView === document {
                clip = clip.intersection(document.convert(document.visibleRect, to: frame))
            }
            let rect = view.convert(layer.convert(layer.bounds, to: root), to: frame)
            if layer.masksToBounds {
                clip = clip.intersection(rect)
                if layer.cornerRadius > 0 { corners = (rect, min(layer.cornerRadius, rect.width / 2, rect.height / 2)) }
            }
            let fill = matrix(of: layer.compositingFilter)
            if let matrix = fill ?? layer.filters?.lazy.compactMap({ matrix(of: $0) }).first {
                return found.append(Vibrancy(layer: layer, matrix: matrix, fill: fill != nil, rect: rect, clip: clip, corners: corners))
            }
            for sublayer in layer.sublayers ?? [] { walk(sublayer, clip: clip, corners: corners) }
        }
        walk(root, clip: shape, corners: nil)
        return found
    }

    /// The color matrix of a vibrancy filter (`vibrantColorMatrix`,
    /// `vibrantColorMatrixSourceOver`); nil for any other.
    static func matrix(of filter: Any?) -> [Float]? {
        guard let filter = filter as? NSObject, !(filter is NSString),
              (filter.value(forKey: "name") as? String)?.hasPrefix("vibrantColorMatrix") == true,
              let value = filter.value(forKey: "inputColorMatrix") as? NSValue else { return nil }
        var matrix = [Float](repeating: 0, count: 20)
        matrix.withUnsafeMutableBytes { value.getValue($0.baseAddress!, size: $0.count) }
        return matrix
    }

    /// Runs `body` with `layers` hidden, then shows them again.
    static func hiding(_ layers: [Vibrancy], _ body: () -> Void) {
        func hide(_ hidden: Bool) {
            CATransaction.begin()
            CATransaction.setDisableActions(true)
            for vibrant in layers { vibrant.layer.isHidden = hidden }
            CATransaction.commit()
        }
        hide(true)
        body()
        hide(false)
    }

    /// Paints the layer into `bitmap`, which covers `bounds` of the frame:
    /// through its mask, the color its matrix makes of each pixel already
    /// drawn there.
    func paint(into bitmap: NSBitmapImageRep, covering bounds: NSRect) {
        let scale = Double(bitmap.pixelsWide) / bounds.width
        let shown = rect.intersection(clip).intersection(bounds)
        guard !shown.isEmpty, bitmap.bitsPerSample == 8, bitmap.samplesPerPixel == 4, !bitmap.isPlanar,
              let data = bitmap.bitmapData, let mask = mask(scale: scale) else { return }
        let premultiplied = !bitmap.bitmapFormat.contains(.alphaNonpremultiplied)
        let (r, a) = bitmap.bitmapFormat.contains(.alphaFirst) ? (1, 0) : (0, 3)
        let m = matrix.map(Double.init)
        // Pixels of the bitmap, rows from its top.
        let columns = Int(((shown.minX - bounds.minX) * scale).rounded())..<Int(((shown.maxX - bounds.minX) * scale).rounded())
        let rows = Int(((bounds.maxY - shown.maxY) * scale).rounded())..<Int(((bounds.maxY - shown.minY) * scale).rounded())
        for row in rows where row >= 0 && row < bitmap.pixelsHigh {
            // The mask's row, from its top: the same point of the frame.
            let y = bounds.maxY - (Double(row) + 0.5) / scale
            let maskRow = Int(((rect.maxY - y) * scale).rounded(.down))
            guard maskRow >= 0, maskRow < mask.height else { continue }
            let line = data + row * bitmap.bytesPerRow
            for column in columns where column >= 0 && column < bitmap.pixelsWide {
                let x = bounds.minX + (Double(column) + 0.5) / scale
                let maskColumn = Int(((x - rect.minX) * scale).rounded(.down))
                guard maskColumn >= 0, maskColumn < mask.width, within(x, y) else { continue }
                // A vibrancy matrix's alpha reads the mask's alpha alone.
                let opacity = min(max(m[18] * Double(mask.alpha[maskRow * mask.width + maskColumn]) / 255 + m[19], 0), 1)
                guard opacity > 0 else { continue }
                let pixel = line + column * 4
                let under = Double(pixel[a]) / 255
                let unscale = premultiplied && under > 0 ? 1 / under : 1
                let back = (0..<3).map { Double(pixel[r + $0]) / 255 * unscale }
                let alpha = under * (1 - opacity) + opacity
                for channel in 0..<3 {
                    let row = channel * 5
                    let color = min(max(m[row] * back[0] + m[row + 1] * back[1] + m[row + 2] * back[2] + m[row + 3] + m[row + 4], 0), 1)
                    pixel[r + channel] = UInt8(((back[channel] * (1 - opacity) + color * opacity) * (premultiplied ? alpha : 1) * 255).rounded())
                }
                pixel[a] = UInt8((alpha * 255).rounded())
            }
        }
    }

    /// Whether the frame's point `x, y` is inside `corners`.
    private func within(_ x: Double, _ y: Double) -> Bool {
        guard let (shape, radius) = corners else { return true }
        let dx = max(shape.minX + radius - x, x - (shape.maxX - radius), 0)
        let dy = max(shape.minY + radius - y, y - (shape.maxY - radius), 0)
        return dx * dx + dy * dy <= radius * radius
    }

    /// The layer's own pixels' alpha, rows from its top.
    private func mask(scale: Double) -> (width: Int, height: Int, alpha: [UInt8])? {
        let width = Int((rect.width * scale).rounded(.up)), height = Int((rect.height * scale).rounded(.up))
        guard width > 0, height > 0 else { return nil }
        var alpha = [UInt8](repeating: 0, count: width * height)
        let drawn: Bool = alpha.withUnsafeMutableBytes { buffer in
            guard let context = CGContext(data: buffer.baseAddress, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width,
                                          space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.alphaOnly.rawValue) else { return false }
            // A flipped layer draws its content from its top.
            if layer.contentsAreFlipped() {
                context.translateBy(x: 0, y: Double(height))
                context.scaleBy(x: 1, y: -1)
            }
            context.scaleBy(x: scale, y: scale)
            context.translateBy(x: -layer.bounds.minX, y: -layer.bounds.minY)
            layer.render(in: context)
            return true
        }
        return drawn ? (width, height, alpha) : nil
    }
}
#endif
