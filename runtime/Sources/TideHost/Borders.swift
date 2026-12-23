#if os(macOS)
import AppKit
import SwiftUI

/// The borders of layers whose rounded corners meet: a pill's.
///
/// SwiftUI gives a stroked rounded shape to its layer, as the layer's own
/// border. A continuous corner runs along each side for more than its
/// radius, and where two do not fit a side the window server draws the
/// shape's own path, pixel for pixel (`CARenderer`, macOS 27.3), while
/// `cacheDisplay` draws the side as a straight bar past the curve.
@MainActor
enum Borders {
    /// How far along a side a continuous corner runs, in radii.
    private static let reach = 1.528665

    /// Runs `body`, which draws `views`, with each such border drawn by a
    /// layer of its path in its place, then gives the layers back as they were.
    static func drawn(in views: [NSView], _ body: () -> Void) {
        let bordered = views.compactMap(\.layer).flatMap(meeting).map { (layer: $0, width: $0.borderWidth, ring: ring(of: $0)) }
        func swap(_ change: () -> Void) {
            CATransaction.begin()
            CATransaction.setDisableActions(true)
            change()
            CATransaction.commit()
        }
        swap {
            for border in bordered {
                border.layer.borderWidth = 0
                border.layer.addSublayer(border.ring)
            }
        }
        body()
        swap {
            for border in bordered {
                border.ring.removeFromSuperlayer()
                border.layer.borderWidth = border.width
            }
        }
    }

    /// The layers under `layer`, itself among them, whose border's corners
    /// meet. A radius past half a side is no shape of SwiftUI's, which
    /// holds it to that.
    private static func meeting(_ layer: CALayer) -> [CALayer] {
        guard !layer.isHidden else { return [] }
        let side = min(layer.bounds.width, layer.bounds.height)
        let meets = layer.borderWidth > 0 && layer.cornerCurve == .continuous && layer.maskedCorners.rawValue == 15
            && layer.cornerRadius <= side / 2 && layer.cornerRadius * reach > side / 2
        return (meets ? [layer] : []) + (layer.sublayers ?? []).flatMap(meeting)
    }

    /// `layer`'s border, drawn over all it holds, as a border is.
    private static func ring(of layer: CALayer) -> CAShapeLayer {
        let shape = RoundedRectangle(cornerRadius: layer.cornerRadius, style: .continuous)
        let path = CGMutablePath()
        path.addPath(shape.path(in: layer.bounds).cgPath)
        path.addPath(shape.inset(by: layer.borderWidth).path(in: layer.bounds).cgPath)
        let ring = CAShapeLayer()
        ring.path = path
        ring.fillRule = .evenOdd
        ring.fillColor = layer.borderColor
        ring.zPosition = .greatestFiniteMagnitude
        return ring
    }
}
#endif
