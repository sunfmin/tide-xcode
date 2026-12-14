#if os(macOS)
import AppKit
import CoreImage
import Foundation
import TideScene

/// The accessibility elements of a window: SwiftUI's own (the
/// `NSAccessibility` protocol, read by selector) and AppKit's (the attribute
/// API), in one reading. In-process only: the cross-process API, which
/// reaches other apps, is never used.
@MainActor
enum Accessibility {
    /// Asks AppKit to build the accessibility elements of every window the
    /// host draws: SwiftUI makes them only when something reads them, and an
    /// offscreen window is never read by the system.
    static func enable() {
        NSApp.accessibilitySetValue(true, forAttribute: NSAccessibility.Attribute(rawValue: "AXEnhancedUserInterface"))
    }

    static func attribute(_ element: NSObject, _ name: String) -> Any? {
        let selector = NSSelectorFromString("accessibility" + name)
        if element.responds(to: selector), let value = element.value(forKey: "accessibility" + name) { return value }
        return element.accessibilityAttributeValue(NSAccessibility.Attribute(rawValue: "AX" + name))
    }

    static func string(_ element: NSObject, _ name: String) -> String? {
        (attribute(element, name) as? String).flatMap { $0.isEmpty ? nil : $0 }
    }

    static func flag(_ element: NSObject, _ name: String) -> Bool? {
        let selector = NSSelectorFromString("isAccessibility" + name)
        if element.responds(to: selector) { return element.value(forKey: "accessibility" + name) as? Bool }
        return (element.accessibilityAttributeValue(NSAccessibility.Attribute(rawValue: "AX" + name)) as? NSNumber)?.boolValue
    }

    static func children(_ element: NSObject) -> [NSObject] {
        (attribute(element, "Children") as? [Any])?.compactMap { $0 as? NSObject } ?? []
    }

    /// Every element under `root` that carries an identifier, in reading
    /// order, with the element's screen frame.
    static func identified(under root: NSObject) -> [(id: String, element: NSObject)] {
        var found: [(String, NSObject)] = []
        func walk(_ element: NSObject) {
            if let id = string(element, "Identifier") { found.append((id, element)) }
            for child in children(element) { walk(child) }
        }
        walk(root)
        return found
    }

    /// The name VoiceOver reads of `element`: its label, its title, or
    /// the text of the element titling it, as a `Picker`'s or a
    /// `TextField`'s label titles it.
    static func name(_ element: NSObject) -> String? {
        string(element, "Label") ?? string(element, "Title") ?? (attribute(element, "TitleUIElement") as? NSObject).flatMap {
            string($0, "Value") ?? string($0, "Label") ?? string($0, "Title")
        }
    }

    static func frame(_ element: NSObject) -> NSRect? {
        if let frame = attribute(element, "Frame") as? NSRect { return frame }
        guard let position = (attribute(element, "Position") as? NSValue)?.pointValue,
              let size = (attribute(element, "Size") as? NSValue)?.sizeValue else { return nil }
        return NSRect(origin: position, size: size)
    }

    /// Presses `element` as an assistive client would: the view's own
    /// action runs.
    static func press(_ element: NSObject) {
        let selector = NSSelectorFromString("accessibilityPerformPress")
        if element.responds(to: selector) {
            _ = element.perform(selector)
        } else {
            element.accessibilityPerformAction(.press)
        }
    }
}

/// What draws a session on the macOS host: an offscreen AppKit window, its
/// accessibility elements read in process, its fields edited through the
/// window's own field editor.
@MainActor
final class Canvas {
    let window: NSWindow
    private var view: NSView?
    /// Whether the whole window, its title bar and toolbar among it, is the
    /// variant's size, as a device's screen holds its bars: a store
    /// screenshot's. Otherwise the view is, and the bars are drawn above it.
    private let whole: Bool
    /// The points the bars take, which a `whole` window draws its view that
    /// much shorter by: measured on each draw.
    private var bars: Double = 0

    init(_ variant: Variant, whole: Bool) {
        self.whole = whole
        window = HostWindow(
            contentRect: NSRect(x: -20_000, y: -20_000, width: variant.width, height: variant.height),
            styleMask: [.titled, .fullSizeContentView], backing: .buffered, defer: false
        )
        window.isReleasedWhenClosed = false
        window.appearance = NSAppearance(named: variant.dark ? .darkAqua : .aqua)
    }

    /// What a capture on this host leaves out, of the Mac it draws: it
    /// draws Mac variants alone (ADR 0016).
    static func approximations(of variant: Variant) -> [String] {
        [
            "the window's toolbar is macOS's: navigation bars and titles are drawn as a Mac draws them",
            "the window's title is resolved by AppKit in the host's language, not the variant's locale",
            "a focused field draws its caret but no focus ring",
            "Liquid Glass is drawn opaque, its tint or the material a focused window shows, with nothing of what lies behind it",
            "a sheet is drawn by the host over its window, centered below the toolbar, with a shadow of its own; an alert is not drawn, and fails its scenario",
        ]
    }

    func show(_ variant: Variant) {
        window.appearance = NSAppearance(named: variant.dark ? .darkAqua : .aqua)
        window.setContentSize(NSSize(width: variant.width, height: variant.height))
    }

    /// Draws `request` until the frame is complete. A `whole` window is
    /// drawn again with its view shorter by the bars it measured, and
    /// refused unless it is then the variant's size.
    func draw(_ module: LoadedModule, _ request: RenderRequest, fresh: Bool, of scenario: String) throws {
        let variant = request.variant
        let frame = try drawOnce(module, request, fresh: fresh)
        guard whole, frame.bounds.height != variant.height else { return }
        bars = frame.bounds.height - (variant.height - bars)
        window.setContentSize(NSSize(width: variant.width, height: variant.height))
        let redrawn = try drawOnce(module, request, fresh: false)
        guard redrawn.bounds.size == NSSize(width: variant.width, height: variant.height) else {
            throw HostError.refused("the window of \(scenario) is \(redrawn.bounds.size), not \(variant.id)'s \(variant.width)x\(variant.height) points")
        }
    }

    private func drawOnce(_ module: LoadedModule, _ request: RenderRequest, fresh: Bool) throws -> NSView {
        var drawing = request
        drawing.variant.height -= bars
        let drawn = try module.render(drawing, into: fresh ? nil : view)
        if drawn !== view {
            place(drawn)
        } else {
            settle()
        }
        return window.contentView?.superview ?? drawn
    }

    /// Makes `view` the window's content and draws it as a window shown on
    /// screen first is.
    func place(_ view: NSView) {
        self.view = view
        window.contentView = view
        // A new view takes a second pass: the toolbar's inset reaches its
        // content only after its first layout.
        settle()
        settle()
        (window as? HostWindow)?.focusAsShown()
        settle()
    }

    /// A turn of the run loop lets SwiftUI apply the change and run its
    /// onAppear and onChange (focus, scroll); then the frame is laid out
    /// and drawn.
    private func settle(waiting: TimeInterval = 0) {
        let frame = window.contentView?.superview ?? window.contentView!
        RunLoop.main.run(mode: .default, before: Date().addingTimeInterval(waiting))
        frame.layoutSubtreeIfNeeded()
        frame.display()
        for sheet in sheets {
            sheet.appearance = window.appearance
            sheet.contentView?.layoutSubtreeIfNeeded()
        }
    }

    /// One turn of the run loop, waiting a few milliseconds for work queued
    /// on it (a binding's update, a field's text reaching its element),
    /// then the frame laid out and drawn.
    func turn() { settle(waiting: 0.005) }

    func png(_ rect: Rect? = nil, scale: Int = 2, opaque: Bool = false) throws -> (png: Data, width: Int, height: Int) {
        let frame = window.contentView?.superview ?? window.contentView!
        let whole = frame.bounds
        let bounds = rect.map { NSRect(x: Double($0.x), y: whole.height - Double($0.y + $0.height), width: Double($0.width), height: Double($0.height)) }
            .map { $0.intersection(whole) } ?? whole
        func make(alpha: Bool) throws -> NSBitmapImageRep {
            guard bounds.width >= 1, bounds.height >= 1, let made = NSBitmapImageRep(
                bitmapDataPlanes: nil, pixelsWide: Int(bounds.width * Double(scale)), pixelsHigh: Int(bounds.height * Double(scale)),
                bitsPerSample: 8, samplesPerPixel: alpha ? 4 : 3, hasAlpha: alpha, isPlanar: false,
                colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 32
            ) else { throw HostError.refused("no bitmap of \(bounds.size) at \(scale)x") }
            made.size = bounds.size
            return made
        }
        let drawn = try make(alpha: true)
        frame.cacheDisplay(in: bounds, to: drawn)
        if #available(macOS 26, *) { drawGlass(of: frame, in: bounds, into: drawn) }
        drawSheets(in: bounds, into: drawn)
        var bitmap = drawn
        if opaque {
            bitmap = try make(alpha: false)
            NSGraphicsContext.saveGraphicsState()
            NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
            window.effectiveAppearance.performAsCurrentDrawingAppearance {
                NSColor.windowBackgroundColor.setFill()
                NSRect(origin: .zero, size: bounds.size).fill()
            }
            drawn.draw(in: NSRect(origin: .zero, size: bounds.size))
            NSGraphicsContext.restoreGraphicsState()
        }
        guard let png = bitmap.representation(using: .png, properties: [:]) else {
            throw HostError.refused("the frame does not encode as PNG")
        }
        return (png, bitmap.pixelsWide, bitmap.pixelsHigh)
    }

    /// Draws each glass as a focused window does, its content over it: the
    /// window server composites glass, and `cacheDisplay` leaves it
    /// transparent. A glass AppKit tints (a `.borderedProminent` toolbar
    /// button's) is filled with its tint; any other with the material a
    /// focused window shows (measured on the on-screen pixels of a key
    /// window on macOS 27.2): a panel standing on nothing drawn (a
    /// sidebar's) #EEEEEE light, #252525 dark; a platter over drawn content
    /// (a plain toolbar button's) #F9F9F9 light, #3A3A3A dark.
    @available(macOS 26, *)
    private func drawGlass(of frame: NSView, in bounds: NSRect, into bitmap: NSBitmapImageRep) {
        func glasses(_ view: NSView) -> [NSGlassEffectView] {
            [view as? NSGlassEffectView].compactMap { $0 } + view.subviews.flatMap(glasses)
        }
        let scale = Double(bitmap.pixelsWide) / bounds.width
        /// Whether nothing is drawn yet at `point`, in frame points.
        func bare(_ point: NSPoint) -> Bool {
            let x = Int((point.x - bounds.minX) * scale), y = bitmap.pixelsHigh - 1 - Int((point.y - bounds.minY) * scale)
            guard (0..<bitmap.pixelsWide).contains(x), (0..<bitmap.pixelsHigh).contains(y) else { return false }
            return (bitmap.colorAt(x: x, y: y)?.alphaComponent ?? 0) < 0.01
        }
        NSGraphicsContext.saveGraphicsState()
        defer { NSGraphicsContext.restoreGraphicsState() }
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
        NSRect(origin: .zero, size: bounds.size).clip()
        // Frame points: the bitmap starts at `bounds`.
        NSGraphicsContext.current?.cgContext.translateBy(x: -bounds.minX, y: -bounds.minY)
        for glass in glasses(frame) where !glass.isHiddenOrHasHiddenAncestor {
            let shape = glass.convert(glass.bounds, to: frame)
            let shown = shape.intersection(bounds)
            guard !shown.isEmpty else { continue }
            let panel = bare(NSPoint(x: shown.midX, y: shown.midY))
            let radius = min(glass.cornerRadius, shape.height / 2, shape.width / 2)
            glass.effectiveAppearance.performAsCurrentDrawingAppearance {
                let dark = glass.effectiveAppearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
                let material = panel ? (dark ? 0x25 : 0xEE) : (dark ? 0x3A : 0xF9)
                (glass.tintColor ?? NSColor(srgbRed: Double(material) / 255, green: Double(material) / 255, blue: Double(material) / 255, alpha: 1)).setFill()
            }
            NSBezierPath(roundedRect: shape, xRadius: radius, yRadius: radius).fill()
            guard let content = glass.contentView else { continue }
            // A scroll view in a glass draws none of its clip view (a
            // sidebar's list, its rows): each clip view is drawn over it.
            func clips(_ view: NSView) -> [NSClipView] {
                [view as? NSClipView].compactMap { $0 } + view.subviews.flatMap(clips)
            }
            for view in [content] + clips(content) where !view.isHiddenOrHasHiddenAncestor {
                drawVibrantly(view, in: frame)
            }
        }
    }

    /// Draws `view` in `frame`'s points into the current context as the
    /// window server composites it over glass. Its content there is vibrant:
    /// each layer of text or a symbol carries a `vibrantColorMatrix` filter,
    /// the colour matrix the window server maps its pixels by (a dark
    /// sidebar's black text to white, a light toolbar button's white symbol
    /// to black), which `cacheDisplay` leaves out. So `view` is drawn without
    /// those layers, then each of them alone, through its own matrix.
    @available(macOS 26, *)
    private func drawVibrantly(_ view: NSView, in frame: NSView) {
        func owned(_ view: NSView) -> [(NSView, CALayer)] {
            (view.layer.map { [(view, $0)] } ?? []) + view.subviews.flatMap(owned)
        }
        let owners = owned(view)
        /// Each sublayer a view owns directly (not another view's backing
        /// layer), with that view.
        let backing = Set(owners.map { ObjectIdentifier($0.1) })
        let vibrant: [(NSView, CALayer, [CGFloat])] = owners.flatMap { owner, layer in
            (layer.sublayers ?? []).filter { !backing.contains(ObjectIdentifier($0)) && !$0.isHidden }.compactMap { sublayer in
                Canvas.vibrantMatrix(of: sublayer).map { (owner, sublayer, $0) }
            }
        }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        vibrant.forEach { $0.1.isHidden = true }
        let drawn = view.bitmapImageRepForCachingDisplay(in: view.bounds)
        drawn.map { view.cacheDisplay(in: view.bounds, to: $0) }
        vibrant.forEach { $0.1.isHidden = false }
        CATransaction.commit()
        drawn?.draw(in: view.convert(view.bounds, to: frame), from: .zero, operation: .sourceOver, fraction: 1, respectFlipped: true, hints: nil)
        let scale = window.backingScaleFactor
        for (owner, layer, matrix) in vibrant {
            let size = layer.bounds.size
            let (wide, high) = (Int((size.width * scale).rounded(.up)), Int((size.height * scale).rounded(.up)))
            guard wide > 0, high > 0, let srgb = CGColorSpace(name: CGColorSpace.sRGB),
                  let context = CGContext(data: nil, width: wide, height: high, bitsPerComponent: 8, bytesPerRow: 0, space: srgb,
                                          bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { continue }
            // Layer points, top down as a layer draws.
            context.translateBy(x: 0, y: CGFloat(high))
            context.scaleBy(x: scale, y: -scale)
            context.translateBy(x: -layer.bounds.minX, y: -layer.bounds.minY)
            layer.render(in: context)
            if let glyphs = layer.contents as? NSObject, String(describing: type(of: glyphs)) == "CATintedImage" {
                // Text: a mask of its glyphs, which `render(in:)` draws black,
                // in its tint, or with none in the colour the matrix maps
                // (measured on a key window's pixels on macOS 27.2: a light
                // sidebar's section header #A1A1A1 is white less 0.4, a dark
                // one's #585858 black plus 0.3).
                let tint = glyphs.responds(to: NSSelectorFromString("tint"))
                    ? glyphs.perform(NSSelectorFromString("tint"))?.takeUnretainedValue() : nil
                let dark = owner.effectiveAppearance.bestMatch(from: [.vibrantLight, .vibrantDark]) == .vibrantDark
                context.setBlendMode(.sourceIn)
                context.setFillColor(tint.flatMap { CFGetTypeID($0) == CGColor.typeID ? ($0 as! CGColor) : nil } ?? CGColor(gray: dark ? 0 : 1, alpha: 1))
                context.fill(layer.bounds)
            }
            guard let raw = context.makeImage() else { continue }
            let mapped = CIImage(cgImage: raw).applyingFilter("CIColorMatrix", parameters: [
                "inputRVector": CIVector(x: matrix[0], y: matrix[1], z: matrix[2], w: matrix[3]),
                "inputGVector": CIVector(x: matrix[5], y: matrix[6], z: matrix[7], w: matrix[8]),
                "inputBVector": CIVector(x: matrix[10], y: matrix[11], z: matrix[12], w: matrix[13]),
                "inputAVector": CIVector(x: matrix[15], y: matrix[16], z: matrix[17], w: matrix[18]),
                "inputBiasVector": CIVector(x: matrix[4], y: matrix[9], z: matrix[14], w: matrix[19]),
            ]).applyingFilter("CIColorClamp")
            guard let image = CIContext(options: [.workingColorSpace: srgb]).createCGImage(mapped, from: CGRect(x: 0, y: 0, width: wide, height: high), format: .RGBA8, colorSpace: srgb)
            else { continue }
            // Where the layer lies: in its owner's layer, then the owner's
            // points, then the frame's.
            guard let ownerLayer = owner.layer else { continue }
            var rect = layer.convert(layer.bounds, to: ownerLayer)
            if ownerLayer.contentsAreFlipped() != owner.isFlipped { rect.origin.y = owner.bounds.height - rect.maxY }
            NSImage(cgImage: image, size: rect.size).draw(in: owner.convert(rect, to: frame), from: .zero, operation: .sourceOver, fraction: 1, respectFlipped: true, hints: nil)
        }
    }

    /// The colour matrix of `layer`'s `vibrantColorMatrix` filter, its
    /// twenty values row by row; nil for a layer without one.
    static func vibrantMatrix(of layer: CALayer) -> [CGFloat]? {
        for case let filter as NSObject in layer.filters ?? [] where (filter.value(forKey: "name") as? String) == "vibrantColorMatrix" {
            guard let value = filter.value(forKey: "inputColorMatrix") as? NSValue else { continue }
            var matrix = [Float](repeating: 0, count: 20)
            value.getValue(&matrix, size: MemoryLayout<Float>.size * 20)
            return matrix.map { CGFloat($0) }
        }
        return nil
    }

    /// Every window presented over this one: a `.sheet`'s, a window SwiftUI
    /// makes and attaches only to a window shown, which this one never is
    /// (ADR 0007); an alert's, which AppKit attaches as a sheet.
    private var presented: [NSWindow] {
        NSApplication.shared.windows.filter { $0 !== window && Canvas.parent(of: $0) === window }
    }

    /// The window `presented` is presented over: AppKit's sheet parent,
    /// its parent window, or the window of the view a SwiftUI sheet's
    /// window was presented from. That one SwiftUI keeps in no public
    /// property: read from the sheet window's stored `sheetDelegate`, whose
    /// `host` is the presenting hosting view (macOS 27.2).
    private static func parent(of presented: NSWindow) -> NSWindow? {
        func stored(_ name: String, of value: Any) -> Any? {
            Mirror(reflecting: value).children.first { $0.label == name }?.value
        }
        let presenter = stored("sheetDelegate", of: presented).flatMap { $0 as? NSObject }.flatMap { stored("host", of: $0) as? NSView }
        return presented.sheetParent ?? presented.parent ?? presenter?.window
    }

    /// The `.sheet`s SwiftUI presents over the window: drawn over it by
    /// `png`, at `placement`, and read with it.
    private var sheets: [NSWindow] { presented.filter(Canvas.isSheet) }

    /// Whether `presented` is a SwiftUI sheet's window, which AppKit never
    /// attached: an alert is attached as AppKit's sheet.
    private static func isSheet(_ presented: NSWindow) -> Bool { presented.sheetParent == nil && presented.parent == nil }

    /// What is presented over the window that `png` does not draw, each
    /// named (`an alert`): its capture shows the window without it.
    var undrawn: [String] {
        presented.filter { !Canvas.isSheet($0) }.map { $0 is NSPanel && String(describing: type(of: $0)).contains("Alert") ? "an alert" : "a window (\(type(of: $0)))" }
    }

    /// Where `sheet`'s content is drawn, in the window's points from its
    /// bottom left: as the Mac attaches a sheet, centered, its top at the
    /// bottom of the toolbar.
    private func placement(of sheet: NSWindow) -> NSRect {
        let size = sheet.contentView?.frame.size ?? .zero
        let top = window.contentLayoutRect.maxY
        return NSRect(x: ((window.frame.width - size.width) / 2).rounded(), y: top - size.height, width: size.width, height: size.height)
    }

    /// Every window drawn into the frame, with the accessibility elements
    /// it draws (the window's, its toolbar among them; a sheet's content
    /// alone, never its window's title bar, which no sheet shows) and what
    /// makes a screen frame of its own one of the scene's, in the window's
    /// points from its top left: the window, then each sheet as `placement`
    /// draws it.
    private var drawnWindows: [(window: NSWindow, elements: [NSObject], inScene: (NSRect) -> CGRect)] {
        let scene = window.frame
        func inScene(_ frame: NSRect) -> CGRect {
            CGRect(x: frame.minX - scene.minX, y: scene.maxY - frame.maxY, width: frame.width, height: frame.height)
        }
        return [(window, Accessibility.children(window), inScene)] + sheets.compactMap { sheet in
            guard let content = sheet.contentView else { return nil }
            let shown = sheet.convertToScreen(content.convert(content.bounds, to: nil))
            let drawn = window.convertToScreen(placement(of: sheet))
            return (sheet, [content], { inScene($0.offsetBy(dx: drawn.minX - shown.minX, dy: drawn.minY - shown.minY)) })
        }
    }

    /// Draws each sheet's content over the frame, at its `placement`, on
    /// the window's background, rounded and shadowed as the Mac draws a
    /// sheet: the window server composites a sheet, `cacheDisplay` not.
    private func drawSheets(in bounds: NSRect, into bitmap: NSBitmapImageRep) {
        let sheets = self.sheets
        guard !sheets.isEmpty else { return }
        NSGraphicsContext.saveGraphicsState()
        defer { NSGraphicsContext.restoreGraphicsState() }
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
        NSRect(origin: .zero, size: bounds.size).clip()
        NSGraphicsContext.current?.cgContext.translateBy(x: -bounds.minX, y: -bounds.minY)
        for sheet in sheets {
            guard let content = sheet.contentView, let image = content.bitmapImageRepForCachingDisplay(in: content.bounds) else { continue }
            content.cacheDisplay(in: content.bounds, to: image)
            let place = placement(of: sheet)
            let shape = NSBezierPath(roundedRect: place, xRadius: Canvas.sheetRadius, yRadius: Canvas.sheetRadius)
            NSGraphicsContext.saveGraphicsState()
            let shadow = NSShadow()
            shadow.shadowBlurRadius = 24
            shadow.shadowOffset = NSSize(width: 0, height: -8)
            shadow.shadowColor = NSColor.black.withAlphaComponent(0.3)
            shadow.set()
            sheet.effectiveAppearance.performAsCurrentDrawingAppearance { NSColor.windowBackgroundColor.setFill() }
            shape.fill()
            NSGraphicsContext.restoreGraphicsState()
            NSGraphicsContext.saveGraphicsState()
            shape.addClip()
            image.draw(in: place, from: .zero, operation: .sourceOver, fraction: 1, respectFlipped: true, hints: nil)
            NSGraphicsContext.restoreGraphicsState()
        }
    }

    /// The corner radius a sheet is drawn with.
    static let sheetRadius = 16.0

    func close() {
        for sheet in presented { sheet.close() }
        window.contentView = nil
        view = nil
        window.close()
    }

    /// The scene's size in points.
    var size: CGSize { window.contentView?.bounds.size ?? .zero }

    /// Whether the window draws in the dark appearance.
    var dark: Bool { window.effectiveAppearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua }

    /// What the window's accessibility elements carrying an identifier
    /// read, in reading order, then each sheet's drawn over it, framed
    /// where it is drawn.
    func readings() -> [Reading] {
        // The whole window, its toolbar among it: a Mac app's global
        // actions live there.
        guard window.contentView != nil else { return [] }
        return drawnWindows.flatMap { _, elements, inScene in elements.flatMap { Accessibility.identified(under: $0) }.map { ($0.id, $0.element, inScene) } }.map { id, element, inScene in
            let role = Accessibility.string(element, "Role") ?? ""
            let field = role == "AXTextField" || role == "AXTextArea"
            // SwiftUI answers `accessibilityValue(_:)` as the value's
            // description; a field's text is its value.
            let shown = Accessibility.attribute(element, "Value").flatMap { $0 as? String } ?? Accessibility.string(element, "ValueDescription")
            // Screen points, from the bottom left, made the scene's.
            let frame = Accessibility.frame(element).map(inScene)
            return Reading(
                id: id, element: element, button: role == "AXButton", field: field,
                secure: Accessibility.string(element, "Subrole") == "AXSecureTextField",
                disabled: Accessibility.flag(element, "Enabled") == false, selected: Accessibility.flag(element, "Selected") == true,
                label: Accessibility.string(element, "Label") ?? Accessibility.string(element, "Title"), shown: shown, frame: frame
            )
        }
    }

    /// The evidence's roles of AppKit's accessibility roles that need no
    /// more than the role to tell.
    private static let roles: [String: String] = [
        "AXButton": "button", "AXTextField": "text_field", "AXTextArea": "text_field", "AXStaticText": "text",
        "AXHeading": "text", "AXImage": "image", "AXCheckBox": "toggle", "AXSwitch": "toggle", "AXLink": "link",
        "AXSlider": "slider", "AXPopUpButton": "picker", "AXMenuButton": "menu", "AXRadioButton": "tab",
        "AXToolbar": "toolbar", "AXGroup": "container", "AXScrollArea": "container",
    ]

    /// Every element of the window, its toolbar among them, and of each
    /// sheet drawn over it, framed where it is drawn, as the evidence reads
    /// it: text the toolbar holds its title, a heading; the toolbar
    /// item SwiftUI's navigation stack adds `back`; the first pane of a
    /// split view beside another the `sidebar`.
    func found() -> [Found] {
        let scene = window.frame
        var found: [Found] = []
        // `control`: the stock control `element` is a part of, if any.
        func walk(_ element: NSObject, _ inScene: @escaping (NSRect) -> CGRect, of control: NSObject? = nil) {
            let role = Accessibility.string(element, "Role") ?? ""
            let children = Accessibility.children(element)
            if role == "AXSplitGroup", let first = children.first,
               children.contains(where: { Accessibility.string($0, "Role") == "AXSplitter" }),
               let pane = Accessibility.frame(first).map(inScene), pane.width < scene.width {
                found.append(Found(id: nil, role: "sidebar", frame: pane))
            }
            if var mapped = Canvas.roles[role], let frame = Canvas.drawnFrame(element).map(inScene) {
                if mapped == "button", Canvas.isBack(element) { mapped = "back" }
                let value = Accessibility.attribute(element, "Value") as? String
                // A part is named as its control: a scroller, which no app
                // names, by its role (`scroll bar`), as VoiceOver reads it.
                let label = control.map { Accessibility.name($0) ?? Accessibility.string($0, "RoleDescription") }
                    ?? Accessibility.name(element)
                let text = mapped == "text" || mapped == "text_field" ? (value ?? (mapped == "text" ? label : nil)) : nil
                let acted = !["text", "image", "container", "toolbar"].contains(mapped)
                found.append(Found(
                    id: mapped == "back" ? nil : Accessibility.string(element, "Identifier"), role: mapped,
                    label: label ?? (mapped == "text" ? text : nil), text: text, frame: frame,
                    enabled: !acted || Accessibility.flag(element, "Enabled") != false, heading: role == "AXHeading",
                    part: control != nil
                ))
            }
            let stock = Canvas.stockControls.contains(role) ? element : control
            for child in children { walk(child, inScene, of: stock) }
        }
        for (_, elements, inScene) in drawnWindows {
            for element in elements { walk(element, inScene) }
        }
        // The toolbar's text is the window's title, wherever its element hangs.
        let bars = found.filter { $0.role == "toolbar" }.map(\.frame)
        return found.map { item in
            guard item.role == "text", bars.contains(where: { $0.contains(item.frame) }) else { return item }
            var title = item
            title.heading = true
            title.id = item.id ?? "navigation-title"
            return title
        }
    }

    /// AppKit's stock controls whose parts are elements of their own (a
    /// stepper's arrows, a scroller's arrows and pages): each part is read
    /// as its control's, named as it is.
    private static let stockControls: Set<String> = ["AXIncrementor", "AXScrollBar"]

    /// The toolbar item `element` is the viewer of, if it is one.
    private static func toolbarItem(_ element: NSObject) -> NSToolbarItem? {
        guard element.responds(to: NSSelectorFromString("item")) else { return nil }
        return element.value(forKey: "item") as? NSToolbarItem
    }

    /// Whether `element` is the back button of a navigation stack: the
    /// toolbar item SwiftUI adds for it, read from the item's viewer.
    private static func isBack(_ element: NSObject) -> Bool {
        toolbarItem(element)?.itemIdentifier.rawValue.hasSuffix("navigationStack.back") == true
    }

    /// `element`'s screen frame as it is drawn: a toolbar item's, the
    /// control its viewer holds, never the slot the viewer takes of the
    /// toolbar's height.
    private static func drawnFrame(_ element: NSObject) -> NSRect? {
        guard toolbarItem(element) != nil, let viewer = element as? NSView, let window = viewer.window else {
            return Accessibility.frame(element)
        }
        let held = viewer.subviews.filter { !$0.isHidden }.map { $0.convert($0.bounds, to: nil) }
        guard let first = held.first else { return Accessibility.frame(element) }
        return window.convertToScreen(held.dropFirst().reduce(first) { $0.union($1) })
    }

    /// Presses `element` as an assistive client would: the view's own
    /// action runs.
    func press(_ element: NSObject) -> Bool {
        Accessibility.press(element)
        return true
    }

    /// The field drawn at `element`, made first responder, edited through
    /// the window's field editor.
    func editor(for element: NSObject) -> FieldEditor? {
        guard let field = textField(at: Accessibility.frame(element)), let shown = field.window, shown.makeFirstResponder(field),
              let editor = shown.fieldEditor(false, for: field) as? NSTextView
        else { return nil }
        return FieldEditor(editor)
    }

    /// Scrolls the scroll view under the scene point `x, y` by `dx, dy`,
    /// held to its content; false when none is there.
    func scroll(x: Double, y: Double, dx: Double, dy: Double) -> Bool {
        guard let root = window.contentView else { return false }
        let point = NSPoint(x: x, y: root.bounds.height - y)
        guard let scroll = root.hitTest(point)?.enclosingScrollView else { return false }
        let clip = scroll.contentView
        let most = NSPoint(x: max(0, (scroll.documentView?.frame.width ?? 0) - clip.bounds.width),
                           y: max(0, (scroll.documentView?.frame.height ?? 0) - clip.bounds.height))
        let to = NSPoint(x: min(max(clip.bounds.origin.x + dx, 0), most.x),
                         y: min(max(clip.bounds.origin.y + (clip.isFlipped ? dy : -dy), 0), most.y))
        clip.scroll(to: to)
        scroll.reflectScrolledClipView(clip)
        return true
    }

    /// Every scroll view of the window: its content and the part shown.
    func scrollAreas() -> [ScrollArea] {
        guard let root = window.contentView else { return [] }
        func all(_ view: NSView) -> [NSScrollView] {
            ((view as? NSScrollView).map { [$0] } ?? []) + view.subviews.flatMap(all)
        }
        // Window points, from the bottom left, made the scene's as `readings`
        // makes an element's screen frame.
        let scene = window.frame
        func inScene(_ view: NSView, _ rect: NSRect) -> CGRect {
            let frame = window.convertToScreen(view.convert(rect, to: nil))
            return CGRect(x: frame.minX - scene.minX, y: scene.maxY - frame.maxY, width: frame.width, height: frame.height)
        }
        return all(root).compactMap { scroll in
            guard let content = scroll.documentView else { return nil }
            return ScrollArea(content: inScene(content, content.bounds), shown: inScene(scroll.contentView, scroll.contentView.bounds))
        }
    }

    /// The editable AppKit field drawn where `frame` (screen points, of the
    /// field's own window: the host window's or a sheet's) is.
    private func textField(at frame: NSRect?) -> NSTextField? {
        guard let frame else { return nil }
        func fields(_ view: NSView) -> [NSTextField] {
            ((view as? NSTextField).map { [$0] } ?? []) + view.subviews.flatMap(fields)
        }
        // Each window's frame view: the toolbar's fields are outside its
        // content view.
        let roots = drawnWindows.compactMap { $0.window.contentView?.superview ?? $0.window.contentView }
        return roots.flatMap(fields).filter(\.isEditable).first { field in
            guard let window = field.window else { return false }
            let shown = window.convertToScreen(field.convert(field.bounds, to: nil))
            return frame.contains(NSPoint(x: shown.midX, y: shown.midY)) || shown.contains(NSPoint(x: frame.midX, y: frame.midY))
        }
    }
}

extension HostRuntime {
    /// The Mac the macOS host runs on: macOS, of the Mac idiom, drawing
    /// every text size as Large (macOS has no Dynamic Type).
    @MainActor static func measure() -> HostRuntime {
        let os = ProcessInfo.processInfo.operatingSystemVersion
        let screen = NSScreen.main
        return HostRuntime(
            pid: getpid(), system: "macOS \(os.majorVersion).\(os.minorVersion)", model: Sysctl.string("hw.model"),
            iOSAppOnMac: false, idiom: "mac", screenScale: Double(screen?.backingScaleFactor ?? 0),
            screenWidth: Double(screen?.frame.width ?? 0), screenHeight: Double(screen?.frame.height ?? 0), textScales: false
        )
    }
}

/// A field's text as the user edits it: AppKit's field editor.
@MainActor
struct FieldEditor {
    let editor: NSTextView

    init(_ editor: NSTextView) { self.editor = editor }

    /// Selects the whole text, or puts the caret after it.
    func select(all: Bool) {
        let length = (editor.string as NSString).length
        editor.setSelectedRange(all ? NSRange(location: 0, length: length) : NSRange(location: length, length: 0))
    }

    func insert(_ text: String) { editor.insertText(text, replacementRange: editor.selectedRange()) }
    func newline() { editor.insertNewline(nil) }
    func backspace() { editor.deleteBackward(nil) }
}

/// An offscreen window that draws as the active one: it is never shown,
/// never takes the user's focus, and its controls look as in a focused app.
final class HostWindow: NSWindow {
    override var isKeyWindow: Bool { true }
    override var isMainWindow: Bool { true }
    override var canBecomeKey: Bool { true }
    // Never ordered in (ADR 0007), so the window server never makes it
    // key: AppKit asks these for the look, and draws the sidebar, the
    // toolbar and every tinted control inactive unless they answer true.
    @objc var hasKeyAppearance: Bool { true }
    @objc var hasMainAppearance: Bool { true }

    /// Gives the window the first responder AppKit gives a window it
    /// orders in, unless the view already took focus. Never ordered in,
    /// the window otherwise keeps focus itself, and a sidebar's selected
    /// row draws the grey of a list without focus (#cacaca), not the
    /// accent. AppKit's own choice, the one it makes before a
    /// window becomes visible: no public call makes it in a window that is
    /// not. A field AppKit would choose is left unfocused: which field has
    /// focus is the session's presentation alone (ADR 0002).
    func focusAsShown() {
        let setUp = NSSelectorFromString("_setUpFirstResponderBeforeBecomingVisible")
        guard firstResponder === self, responds(to: setUp) else { return }
        perform(setUp)
        if firstResponder is NSText || firstResponder is NSTextField {
            makeFirstResponder(self)
        }
    }
}
#endif
