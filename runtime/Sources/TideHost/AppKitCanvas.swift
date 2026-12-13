#if os(macOS)
import AppKit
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
        // Glass, and its tint, came with macOS 26: before it there is none.
        if #available(macOS 26, *) { tintGlass(of: frame, in: bounds, into: drawn) }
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

    /// Fills each glass AppKit tints, a `.borderedProminent` toolbar
    /// button's platter among them, with its tint, its content drawn over
    /// it, as a focused window on screen draws it: the window server
    /// composites the tint, and `cacheDisplay` leaves it out, the button
    /// drawn as untinted as its neighbours.
    @available(macOS 26, *)
    private func tintGlass(of frame: NSView, in bounds: NSRect, into bitmap: NSBitmapImageRep) {
        func tinted(_ view: NSView) -> [NSGlassEffectView] {
            let glass = (view as? NSGlassEffectView).flatMap { $0.tintColor == nil || $0.isHiddenOrHasHiddenAncestor ? nil : $0 }
            return (glass.map { [$0] } ?? []) + view.subviews.flatMap(tinted)
        }
        let glasses = tinted(frame)
        guard !glasses.isEmpty else { return }
        NSGraphicsContext.saveGraphicsState()
        defer { NSGraphicsContext.restoreGraphicsState() }
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
        NSRect(origin: .zero, size: bounds.size).clip()
        // Frame points, made the bitmap's, which starts at `bounds`.
        func drawn(_ view: NSView, _ rect: NSRect) -> NSRect {
            view.convert(rect, to: frame).offsetBy(dx: -bounds.minX, dy: -bounds.minY)
        }
        for glass in glasses {
            let shape = drawn(glass, glass.bounds)
            let radius = min(glass.cornerRadius, shape.height / 2, shape.width / 2)
            glass.effectiveAppearance.performAsCurrentDrawingAppearance { glass.tintColor?.setFill() }
            NSBezierPath(roundedRect: shape, xRadius: radius, yRadius: radius).fill()
            guard let content = glass.contentView,
                  let label = content.bitmapImageRepForCachingDisplay(in: content.bounds) else { continue }
            content.cacheDisplay(in: content.bounds, to: label)
            label.draw(in: drawn(content, content.bounds), from: .zero, operation: .sourceOver, fraction: 1, respectFlipped: true, hints: nil)
        }
    }

    func close() {
        window.contentView = nil
        view = nil
        window.close()
    }

    /// The scene's size in points.
    var size: CGSize { window.contentView?.bounds.size ?? .zero }

    /// Whether the window draws in the dark appearance.
    var dark: Bool { window.effectiveAppearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua }

    /// What the window's accessibility elements carrying an identifier
    /// read, in reading order.
    func readings() -> [Reading] {
        // The whole window, its toolbar among it: a Mac app's global
        // actions live there.
        guard window.contentView != nil else { return [] }
        let root: NSObject = window
        let scene = window.frame
        return Accessibility.identified(under: root).map { id, element in
            let role = Accessibility.string(element, "Role") ?? ""
            let field = role == "AXTextField" || role == "AXTextArea"
            // SwiftUI answers `accessibilityValue(_:)` as the value's
            // description; a field's text is its value.
            let shown = Accessibility.attribute(element, "Value").flatMap { $0 as? String } ?? Accessibility.string(element, "ValueDescription")
            // Screen points, from the bottom left, made the scene's.
            let frame = Accessibility.frame(element).map { frame in
                CGRect(x: frame.minX - scene.minX, y: scene.maxY - frame.maxY, width: frame.width, height: frame.height)
            }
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

    /// Every element of the window, its toolbar among them, as the evidence
    /// reads it: text the toolbar holds its title, a heading; the toolbar
    /// item SwiftUI's navigation stack adds `back`; the first pane of a
    /// split view beside another the `sidebar`.
    func found() -> [Found] {
        let scene = window.frame
        func inScene(_ frame: NSRect) -> CGRect {
            CGRect(x: frame.minX - scene.minX, y: scene.maxY - frame.maxY, width: frame.width, height: frame.height)
        }
        var found: [Found] = []
        func walk(_ element: NSObject) {
            let role = Accessibility.string(element, "Role") ?? ""
            let children = Accessibility.children(element)
            if role == "AXSplitGroup", let first = children.first,
               children.contains(where: { Accessibility.string($0, "Role") == "AXSplitter" }),
               let pane = Accessibility.frame(first), pane.width < scene.width {
                found.append(Found(id: nil, role: "sidebar", frame: inScene(pane)))
            }
            if var mapped = Canvas.roles[role], let frame = Accessibility.frame(element).map(inScene) {
                if mapped == "button", Canvas.isBack(element) { mapped = "back" }
                let value = Accessibility.attribute(element, "Value") as? String
                let label = Accessibility.string(element, "Label") ?? Accessibility.string(element, "Title")
                let text = mapped == "text" || mapped == "text_field" ? (value ?? (mapped == "text" ? label : nil)) : nil
                let control = !["text", "image", "container", "toolbar"].contains(mapped)
                found.append(Found(
                    id: mapped == "back" ? nil : Accessibility.string(element, "Identifier"), role: mapped,
                    label: label ?? (mapped == "text" ? text : nil), text: text, frame: frame,
                    enabled: !control || Accessibility.flag(element, "Enabled") != false, heading: role == "AXHeading"
                ))
            }
            for child in children { walk(child) }
        }
        for child in Accessibility.children(window) { walk(child) }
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

    /// Whether `element` is the back button of a navigation stack: the
    /// toolbar item SwiftUI adds for it, read from the item's viewer.
    private static func isBack(_ element: NSObject) -> Bool {
        guard element.responds(to: NSSelectorFromString("item")),
              let item = element.value(forKey: "item") as? NSToolbarItem else { return false }
        return item.itemIdentifier.rawValue.hasSuffix("navigationStack.back")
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
        guard let field = textField(at: Accessibility.frame(element)), window.makeFirstResponder(field),
              let editor = window.fieldEditor(false, for: field) as? NSTextView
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

    /// The editable AppKit field drawn where `frame` (screen points) is.
    private func textField(at frame: NSRect?) -> NSTextField? {
        // The window's frame view: the toolbar's fields are outside its
        // content view.
        guard let frame, let root = window.contentView?.superview ?? window.contentView else { return nil }
        func fields(_ view: NSView) -> [NSTextField] {
            ((view as? NSTextField).map { [$0] } ?? []) + view.subviews.flatMap(fields)
        }
        return fields(root).filter(\.isEditable).first { field in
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
