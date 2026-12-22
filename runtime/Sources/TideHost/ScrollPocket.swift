#if os(macOS)
import AppKit
import CoreImage

/// A scroll edge effect's pocket: where a scroll view's content runs under
/// a bar, AppKit (macOS 26) blurs it and replays the window's ground over
/// it, both backdrop layers the window server composites and
/// `cacheDisplay` leaves out. A capture without them draws the content
/// sharp and whole through the toolbar (ADR 0024).
@MainActor
struct ScrollPocket {
    /// Where it lies, in the frame's points.
    let shape: NSRect
    /// The widest blur its backdrops apply, in points.
    let radius: Double
    /// How much of the window's ground it replays over the blur that no
    /// layer `cacheDisplay` draws holds: a soft pocket's.
    let ground: Double
    let appearance: NSAppearance

    /// Draws `frame` into `bitmap`, which covers `bounds` of it, by `draw`,
    /// as the window server composites it: each pocket's blur and ground
    /// over what runs under it, then the title bar, its toolbar and a hard
    /// pocket's ground, over that, but for `left`, the title bar's layers
    /// the caller draws itself.
    static func drawing(_ frame: NSView, in bounds: NSRect, into bitmap: NSBitmapImageRep, leaving left: [CALayer], _ draw: () -> Void) {
        let pockets = found(in: frame), bars = Self.bars(of: frame)
        Vibrancy.hiding(bars.compactMap(\.layer), draw)
        NSGraphicsContext.saveGraphicsState()
        defer { NSGraphicsContext.restoreGraphicsState() }
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
        NSRect(origin: .zero, size: bounds.size).clip()
        NSGraphicsContext.current?.cgContext.translateBy(x: -bounds.minX, y: -bounds.minY)
        for pocket in pockets { pocket.blur(bitmap, covering: bounds) }
        for pocket in pockets where pocket.ground > 0 {
            pocket.appearance.performAsCurrentDrawingAppearance { NSColor.windowBackgroundColor.withAlphaComponent(pocket.ground).setFill() }
            pocket.shape.fill(using: .sourceOver)
        }
        for bar in bars {
            guard let drawn = bar.bitmapImageRepForCachingDisplay(in: bar.bounds) else { continue }
            Vibrancy.hiding(left) { bar.cacheDisplay(in: bar.bounds, to: drawn) }
            drawn.draw(in: bar.convert(bar.bounds, to: frame), from: .zero, operation: .sourceOver, fraction: 1, respectFlipped: true, hints: nil)
        }
    }

    /// The title bar of the window `frame` is of, its toolbar in it.
    static func bars(of frame: NSView) -> [NSView] {
        frame.subviews.filter { String(describing: type(of: $0)) == "NSTitlebarContainerView" && !$0.isHidden }
    }

    /// The pockets of `frame` that draw: AppKit keeps one at the top of
    /// every scroll view a bar overlaps, and makes its effect transparent
    /// where the title bar's own (hard) pocket stands in for it, as beside
    /// an inspector (macOS 27.3). Each lies where the views over it leave it
    /// in view: that of a `.clipped()` scroll view that ends at the bar's
    /// foot, nowhere.
    static func found(in frame: NSView) -> [ScrollPocket] {
        Canvas.views(in: frame).compactMap { view in
            guard String(describing: type(of: view)) == "NSScrollPocket", !view.isHiddenOrHasHiddenAncestor else { return nil }
            let shape = view.convert(NSIntersectionRect(view.bounds, view.visibleRect), to: frame)
            guard shape.width >= 1, shape.height >= 1,
                  let effect = view.layer?.sublayers?.first(where: { $0.name == "v8" }), !effect.isHidden, effect.opacity > 0 else { return nil }
            let backdrops = (effect.sublayers ?? []).filter { !$0.isHidden && $0.opacity > 0 && $0.className == "CABackdropLayer" }
            let radius = backdrops.flatMap { $0.filters ?? [] }
                .compactMap { ($0 as? NSObject)?.value(forKey: "inputRadius") as? NSNumber }.map(\.doubleValue).max() ?? 0
            // A replay of the window's ground that holds no layer of its
            // own to draw (a hard pocket's holds its material, which
            // `cacheDisplay` draws), its mask hidden.
            let replays = backdrops.filter { $0.name?.hasSuffix("BackgroundReplay") == true && ($0.sublayers ?? []).allSatisfy(\.isHidden) }
            let ground = 1 - replays.reduce(1) { $0 * (1 - Double($1.opacity)) }
            guard radius > 0 || ground > 0 else { return nil }
            return ScrollPocket(shape: shape, radius: radius, ground: ground, appearance: view.effectiveAppearance)
        }
    }

    /// Blurs the part of `bitmap`, which covers `bounds` of the frame, the
    /// pocket lies on, drawn in the current context in the frame's points.
    func blur(_ bitmap: NSBitmapImageRep, covering bounds: NSRect) {
        let shown = shape.intersection(bounds)
        guard radius > 0, !shown.isEmpty, let picture = bitmap.cgImage else { return }
        let scale = Double(bitmap.pixelsWide) / bounds.width
        // Frame points to pixels from the bitmap's bottom left, as Core Image counts them.
        let toPixels = CGAffineTransform(scaleX: scale, y: scale).translatedBy(x: -bounds.minX, y: -bounds.minY)
        let pixels = shown.applying(toPixels).integral
        let blurred = CIImage(cgImage: picture).clampedToExtent().applyingGaussianBlur(sigma: radius * scale)
        let context = CIContext(options: [.workingColorSpace: NSNull(), .outputColorSpace: NSNull()])
        guard let drawn = context.createCGImage(blurred, from: pixels) else { return }
        NSGraphicsContext.current?.cgContext.draw(drawn, in: pixels.applying(toPixels.inverted()))
    }
}
#endif
