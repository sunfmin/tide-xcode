#if os(macOS)
import AppKit
import Foundation
import SwiftUI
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

    /// The words of `element`'s attribute `name`, nil where it has none. A
    /// toolbar `Menu`'s title is an attributed string, which joins to its
    /// label's words, or holds alone, the name of the symbol the system
    /// marks a menu with, no word of the app's (macOS 27.3).
    static func string(_ element: NSObject, _ name: String) -> String? {
        let value = attribute(element, name)
        let titled = (value as? NSAttributedString)?.string.components(separatedBy: ", ").filter { $0 != "chevron.pulldown" }.joined(separator: ", ")
        return (value as? String ?? titled).flatMap { $0.isEmpty ? nil : $0 }
    }

    /// The words `element` has as its value: a field's or a text's own, or
    /// those the app gives it (`accessibilityValue(_:)`), which SwiftUI
    /// answers as the value's description, a slider's own being a number
    /// (macOS 27.3). Nil where it has none.
    static func value(_ element: NSObject) -> String? {
        attribute(element, "Value") as? String ?? string(element, "ValueDescription")
    }

    /// Whether one adjusts `element` step by step, as VoiceOver does: a
    /// slider, or what the app gives `accessibilityAdjustableAction(_:)`,
    /// to which SwiftUI gives no role (macOS 27.3).
    static func adjusts(_ element: NSObject) -> Bool {
        (element as AnyObject).isAccessibilitySelectorAllowed?(NSSelectorFromString("accessibilityPerformIncrement")) == true
    }

    static func flag(_ element: NSObject, _ name: String) -> Bool? {
        let selector = NSSelectorFromString("isAccessibility" + name)
        if element.responds(to: selector) { return element.value(forKey: "accessibility" + name) as? Bool }
        return (element.accessibilityAttributeValue(NSAccessibility.Attribute(rawValue: "AX" + name)) as? NSNumber)?.boolValue
    }

    static func children(_ element: NSObject) -> [NSObject] {
        LiveMap.own((attribute(element, "Children") as? [Any])?.compactMap { $0 as? NSObject } ?? [], of: element)
    }

    /// Whether `element` is drawn as chosen: its own selection, or that of
    /// the list cell it alone fills. A sidebar's selected row carries its
    /// selection on its cell, never on the button that is the cell's one
    /// element (macOS 27.2).
    static func selected(_ element: NSObject) -> Bool {
        if flag(element, "Selected") == true { return true }
        return cell(filledBy: element).map { flag($0, "Selected") == true } ?? false
    }

    /// Whether `element` alone fills a list cell, a row of a `List`.
    static func fillsARow(_ element: NSObject) -> Bool { cell(filledBy: element) != nil }

    /// The list cell `element` alone fills, if it does.
    private static func cell(filledBy element: NSObject) -> NSObject? {
        guard let cell = attribute(element, "Parent") as? NSObject, string(cell, "Role") == "AXCell",
              children(cell).count == 1 else { return nil }
        return cell
    }

    /// The screen frame of the list row `element` alone fills, when a click
    /// anywhere in that row selects it, as in a `List(selection:)`; nil in a
    /// list that selects nothing, where a click beside `element` does
    /// nothing. The list's delegate says which (macOS 27.2).
    @MainActor static func selectingRow(_ element: NSObject) -> NSRect? {
        guard cell(filledBy: element) != nil, let (table, row) = row(selectedAt: element), let window = table.window else { return nil }
        return window.convertToScreen(table.convert(table.rect(ofRow: row), to: nil))
    }

    /// The list row `element` is drawn in, when its list lets a click
    /// select it.
    @MainActor private static func row(selectedAt element: NSObject) -> (table: NSTableView, row: Int)? {
        var above = attribute(element, "Parent") as? NSObject
        while let next = above, !(next is NSTableView) { above = attribute(next, "Parent") as? NSObject }
        guard let table = above as? NSTableView, let window = table.window, let frame = frame(element) else { return nil }
        let row = table.row(at: table.convert(window.convertPoint(fromScreen: NSPoint(x: frame.midX, y: frame.midY)), from: nil))
        guard row >= 0 else { return nil }
        let selects: Bool
        if let outline = table as? NSOutlineView {
            selects = outline.item(atRow: row).flatMap { outline.delegate?.outlineView?(outline, shouldSelectItem: $0) } ?? false
        } else {
            selects = table.delegate?.tableView?(table, shouldSelectRow: row) ?? false
        }
        return selects ? (table, row) : nil
    }

    /// Selects the list row `element` is drawn in, it alone, as a click on
    /// it does; false in none a click selects.
    @MainActor static func select(rowOf element: NSObject) -> Bool {
        guard let (table, row) = row(selectedAt: element) else { return false }
        table.selectRowIndexes([row], byExtendingSelection: false)
        return table.selectedRowIndexes == [row]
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

    /// The name `element` carries itself.
    static func label(_ element: NSObject) -> String? { string(element, "Label") ?? string(element, "Title") }

    /// The name VoiceOver reads of `element`: its label, its title, or
    /// the text of the element titling it, as a `Picker`'s or a
    /// `TextField`'s label titles it.
    static func name(_ element: NSObject) -> String? {
        label(element) ?? (attribute(element, "TitleUIElement") as? NSObject).flatMap {
            string($0, "Value") ?? string($0, "Label") ?? string($0, "Title")
        }
    }

    /// `element`, or the one it stands for: a window with a toolbar gives its
    /// title's field cell by a proxy of another parent, which has neither
    /// font nor attributed text (macOS 27.3).
    static func real(_ element: NSObject) -> NSObject {
        let real = NSSelectorFromString("realElement")
        return element.responds(to: real) ? element.perform(real)?.takeUnretainedValue() as? NSObject ?? element : element
    }

    /// `element`'s `text` as it is drawn: the font most of it is set in
    /// (`TextFont.most`), the points of the largest it is set in or its control
    /// draws, which a label of its own does not say, and its words set in their fonts, nil where a
    /// run's font is not named or is none this process can make. A run of
    /// no attributes parts the texts a control's label joins, as on iOS
    /// (`Evidence.pieces`), and is kept so. Its AppKit control's font, or
    /// the attributed text of a SwiftUI `Text`, or the attributed label of
    /// its control, names them: as accessibility's own `AXFont`, or, of a
    /// selectable `Text`, which AppKit draws in a view, as an `NSFont`
    /// (macOS 27.2). A control's label is said in
    /// the system's 13 pt regular when `.accessibilityLabel` sets it,
    /// whatever the control draws: where a font of the texts `drawn` in its
    /// frame is not the label's, each run is set in the one
    /// `DrawnFonts.drawing` gives it.
    static func typeset(_ element: NSObject, text: String?, drawn: () -> [(name: String, points: Double)] = { [] }) -> (font: TextFont?, largest: Double?, words: NSAttributedString?) {
        let element = real(element)
        if let own = (element as? NSCell)?.font ?? (element as? NSTextView)?.font ?? (element as? NSControl)?.font {
            return (TextFont(name: own.fontName, points: own.pointSize), own.pointSize, text.flatMap { $0.isEmpty ? nil : NSAttributedString(string: $0, attributes: [.font: own]) })
        }
        guard let (said, labelled) = said(element, text: text) else { return (nil, nil, nil) }
        var runs: [(range: NSRange, font: (name: String, points: Double)?)] = []
        said.enumerateAttributes(in: NSRange(location: 0, length: said.length)) { attributes, range, _ in
            if attributes.isEmpty { return }
            let font = attributes[NSAttributedString.Key("AXFont")] as? [String: Any], own = attributes[.font] as? NSFont
            let name = own?.fontName ?? font?["AXFontName"] as? String, size = own.map { Double($0.pointSize) } ?? (font?["AXFontSize"] as? NSNumber)?.doubleValue
            runs.append((range, name.flatMap { name in size.map { (name, $0) } }))
        }
        let shown = labelled ? drawn() : []
        if let fonts = DrawnFonts.drawing(said: runs.map(\.font), shown: shown) {
            runs = zip(runs, fonts).map { ($0.range, $1) }
        }
        let words = NSMutableAttributedString(string: said.string)
        var known = said.length > 0
        for run in runs {
            guard let font = run.font, let made = Accessibility.font(named: font.name, size: font.points) else { known = false; continue }
            words.addAttribute(.font, value: made, range: run.range)
        }
        let set = runs.compactMap { run in run.font.map { (font: TextFont(name: $0.name, points: $0.points), length: run.range.length) } }
        return (TextFont.most(set), (set.map(\.font.points) + shown.map(\.points)).max(), known ? words : nil)
    }

    /// `element`'s `text` as accessibility gives it attributed: the value's
    /// range of a SwiftUI `Text`, or a control's attributed label, which
    /// says whether it is the label.
    private static func said(_ element: NSObject, text: String?) -> (NSAttributedString, labelled: Bool)? {
        let ranged = NSSelectorFromString("accessibilityAttributedStringForRange:")
        var said: NSAttributedString?
        // The ranges are the value's, and one past its end raises.
        if let text, string(element, "Value").map({ $0 == text }) ?? true, element.responds(to: ranged) {
            typealias Ranged = @convention(c) (AnyObject, Selector, NSRange) -> NSAttributedString?
            said = unsafeBitCast(element.method(for: ranged), to: Ranged.self)(element, ranged, NSRange(location: 0, length: (text as NSString).length))
        }
        if let said, said.length > 0 { return (said, false) }
        guard !(element is NSView) else { return said.map { ($0, false) } }
        return (element.accessibilityAttributeValue(NSAccessibility.Attribute(rawValue: "AXAttributedDescription")) as? NSAttributedString).map { ($0, true) }
    }

    /// The font `name` names: the system's (`.SFNS-Semibold`) by its weight
    /// and design, as AppKit makes none by such a name.
    private static func font(named name: String, size: CGFloat) -> NSFont? {
        guard name.hasPrefix(".") else { return NSFont(name: name, size: size) }
        let weights: [(String, NSFont.Weight)] = [
            ("Ultralight", .ultraLight), ("Thin", .thin), ("Light", .light), ("Medium", .medium),
            ("Semibold", .semibold), ("Bold", .bold), ("Heavy", .heavy), ("Black", .black),
        ]
        let designs: [(String, NSFontDescriptor.SystemDesign)] = [("Rounded", .rounded), ("Mono", .monospaced), ("NewYork", .serif), ("Serif", .serif)]
        let font = NSFont.systemFont(ofSize: size, weight: weights.first { name.contains($0.0) }?.1 ?? .regular)
        let design = designs.first { name.contains($0.0) }?.1
        return design.flatMap(font.fontDescriptor.withDesign).flatMap { NSFont(descriptor: $0, size: size) } ?? font
    }

    static func frame(_ element: NSObject) -> NSRect? {
        if let frame = attribute(element, "Frame") as? NSRect { return frame }
        guard let position = (attribute(element, "Position") as? NSValue)?.pointValue,
              let size = (attribute(element, "Size") as? NSValue)?.sizeValue else { return nil }
        return NSRect(origin: position, size: size)
    }

    /// Presses `element` as an assistive client would: the view's own
    /// action runs. False when it has none.
    static func press(_ element: NSObject) -> Bool {
        let selector = NSSelectorFromString("accessibilityPerformPress")
        guard element.responds(to: selector) else { return false }
        typealias Press = @convention(c) (AnyObject, Selector) -> Bool
        return unsafeBitCast(element.method(for: selector), to: Press.self)(element, selector)
    }
}

/// What draws a session on the macOS host: an offscreen AppKit window, its
/// accessibility elements read in process, its fields edited through the
/// window's own field editor.
@MainActor
final class Canvas {
    let window: HostWindow
    private var view: NSView?
    /// Whether the whole window, its title bar and toolbar among it, is the
    /// variant's size, as a device's screen holds its bars: a store
    /// screenshot's. Otherwise the view is, and the bars are drawn above it.
    private let whole: Bool
    /// The points the bars take, which a `whole` window draws its view that
    /// much shorter by: measured on each draw.
    private var bars: Double = 0
    /// The variant drawn. The window's hosting view, and each sheet's, is
    /// given its locale and layout direction: the window's title, and the
    /// window SwiftUI makes for a sheet, take the process's otherwise.
    private var variant: Variant { didSet { window.variant = variant } }
    private var locale: Locale { Locale(identifier: variant.locale) }
    /// The title bar's ground, as the content asks.
    private let toolbar = WindowToolbar()

    init(_ variant: Variant, whole: Bool) {
        self.whole = whole
        self.variant = variant
        AppDirection.use(variant.layoutDirection)
        window = HostWindow(
            contentRect: NSRect(x: -20_000, y: -20_000, width: variant.width, height: variant.height),
            styleMask: [.titled, .fullSizeContentView], backing: .buffered, defer: false
        )
        window.variant = variant
        window.isReleasedWhenClosed = false
        window.appearance = NSAppearance(named: variant.dark ? .darkAqua : .aqua)
        beApp()
    }

    /// Makes the process the app the variant is of, its direction, its
    /// language and its appearance, before this canvas lays out or draws: another session's
    /// may be of the other. SwiftUI gives a tinted control in a split
    /// view's detail an appearance made of the app's, not the window's
    /// (macOS 27.2): a light app's spinner is black in a dark window.
    private func beApp() {
        AppDirection.use(variant.layoutDirection)
        AppLanguage.use(locale)
        if NSApplication.shared.appearance?.name != window.appearance?.name {
            NSApplication.shared.appearance = window.appearance
        }
    }

    /// What a capture on this host leaves out, of the Mac it draws: it
    /// draws Mac variants alone (ADR 0016).
    static func approximations(of variant: Variant) -> [String] {
        [
            "the window's toolbar is macOS's: navigation bars and titles are drawn as a Mac draws them",
            "a focused field draws its caret but no focus ring",
            "a sidebar's glass is drawn as the window's background under its rows, without the refraction the window server composites; its rows' vibrant text, symbols and selection through their vibrancy's color matrix over that background; a toolbar item over it, its symbol in the label color without its glass platter",
            "what a scroll view runs under the toolbar is blurred and veiled by the window's ground, as a focused window draws it, by a Gaussian blur of the radius its scroll edge effect names, not the window server's own composite",
            "a sheet is drawn by the host over its window, centered below the toolbar, with a shadow of its own; an alert is not drawn, and fails its scenario",
        ] + (HostedLocale.available ? [] : ["a sheet is drawn in the host's locale, not the variant's: this macOS's SwiftUI has no environment override for its window",
                                                "the window's title is in the host's language, not the variant's: this macOS's SwiftUI has no environment override for it"])
            + (AppDirection.available || variant.layoutDirection == .leftToRight ? [] : ["the window's title bar, toolbar and fields are laid out left to right: this macOS's AppKit does not ask for the app's direction where the host answers it"])
            + (variant.layoutDirection == .leftToRight ? [] : ["the window runs right to left, as macOS runs the app for a person who chose its language in System Settings, which sets `AppleTextDirection` beside it: launched with `-AppleLanguages` alone it runs left to right, so add `-AppleTextDirection YES`"])
            + AppLanguage.approximations(of: Locale(identifier: variant.locale))
            + AppAccent.approximations
            + WindowToolbar.approximations
    }

    /// Turns to `variant`. One in another locale or of the other appearance
    /// is drawn in a view of its own: SwiftUI reads a window's title once,
    /// as the view joins it, as a Mac's app takes a language only as it
    /// starts, and keeps the appearance it gave a tinted control (`beApp`)
    /// for as long as the control lives.
    func show(_ variant: Variant) {
        if variant.locale != self.variant.locale || variant.dark != self.variant.dark { view = nil }
        self.variant = variant
        window.appearance = NSAppearance(named: variant.dark ? .darkAqua : .aqua)
        beApp()
        window.setContentSize(NSSize(width: variant.width, height: variant.height))
    }

    /// Draws `request` until the frame is complete. A `whole` window is
    /// drawn again with its view shorter by the bars it measured, and
    /// refused unless it is then the variant's size. It is drawn again in a
    /// new view, laid out at that height from the start as a window opened
    /// at it is: in the one the taller window laid out, AppKit keeps a
    /// scroll view's offset while SwiftUI's elements move with its anchor,
    /// a thread opened at its foot drawn 52 pt short of it and read at it (a
    /// 2026-12-19 QA trial: a caption read in the color of the bubble over it).
    func draw(_ module: LoadedModule, _ request: RenderRequest, fresh: Bool, of scenario: String) throws {
        let variant = request.variant
        let frame = try drawOnce(module, request, fresh: fresh)
        guard whole, frame.bounds.height != variant.height else { return }
        bars = frame.bounds.height - (variant.height - bars)
        window.setContentSize(NSSize(width: variant.width, height: variant.height))
        let redrawn = try drawOnce(module, request, fresh: true)
        guard redrawn.bounds.size == NSSize(width: variant.width, height: variant.height) else {
            throw HostError.refused("the window of \(scenario) is \(redrawn.bounds.size), not \(variant.id)'s \(variant.width)x\(variant.height) points")
        }
    }

    private func drawOnce(_ module: LoadedModule, _ request: RenderRequest, fresh: Bool) throws -> NSView {
        variant = request.variant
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
        // Before it joins the window, which then takes its title from it.
        _ = HostedLocale.give(view, variant)
        window.contentView = view
        // A new view takes a second pass: the toolbar's inset reaches its
        // content only after its first layout.
        settle()
        settle()
        window.focusAsShown()
        settle()
    }

    /// A turn of the run loop lets SwiftUI apply the change and run its
    /// onAppear and onChange (focus, scroll); then the frame is laid out
    /// and drawn.
    private func settle(waiting: TimeInterval = 0, faced: Bool = false) {
        beApp()
        let frame = window.contentView?.superview ?? window.contentView!
        RunLoop.main.run(mode: .default, before: Date().addingTimeInterval(waiting))
        frame.layoutSubtreeIfNeeded()
        frame.display()
        let recleared = toolbar.give(window)
        var relocalized = false, refaced = AppLanguage.give(frame, locale)
        for sheet in sheets {
            sheet.appearance = window.appearance
            HostWindow.drawActive(sheet)
            if let content = sheet.contentView {
                if HostedLocale.give(content, variant) { relocalized = true }
                if AppLanguage.give(content, locale) { refaced = true }
            }
            sheet.contentView?.layoutSubtreeIfNeeded()
        }
        keepMapsDrawing()
        // What was given its bar, its locale or its language's face is drawn in it at
        // the next turn, once for a face: that turn may set the font anew.
        if recleared || relocalized || (refaced && !faced) { settle(faced: refaced) }
    }

    /// One turn of the run loop, waiting a few milliseconds for work queued
    /// on it (a binding's update, a field's text reaching its element),
    /// then the frame laid out and drawn.
    func turn() { settle(waiting: 0.005) }

    /// The window as drawn, or the part of it `rect` covers.
    func drawn(_ rect: Rect? = nil, scale: Int = 2, opaque: Bool = false) throws -> Picture {
        beApp()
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
        let shown = [frame] + sheets.compactMap(\.contentView)
        try Borders.drawn(in: shown) {
            try Vibrancy.hiding(placeholderLabels) {
                // Of what the two above leave each layer.
                try Filters.drawn(in: shown, scale: Double(scale)) {
                    // A column's glass and its content lie under the scroll pockets
                    // and the title bar; a tinted glass is the toolbar's own, over them.
                    var items: [NSView] = []
                    if #available(macOS 26, *) { items = Self.itemsOverColumns(of: frame) }
                    ScrollPocket.drawing(frame, in: bounds, into: drawn, leaving: items.compactMap(\.layer)) {
                        frame.cacheDisplay(in: bounds, to: drawn)
                        drawMarkers(of: frame, in: bounds, into: drawn)
                        if #available(macOS 26, *) { fill(Self.columns(of: frame), of: frame, in: bounds, into: drawn) }
                    }
                    if #available(macOS 26, *) {
                        fill(Self.glasses(of: frame).filter { $0.tintColor != nil }, of: frame, in: bounds, into: drawn)
                        draw(items, of: frame, in: bounds, into: drawn)
                    }
                    drawSheets(in: bounds, into: drawn)
                }
            }
        }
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
        guard let bytes = bitmap.bitmapData else { throw HostError.refused("the frame has no pixels to read") }
        return Picture(
            width: bitmap.pixelsWide, height: bitmap.pixelsHigh, pixels: Data(bytes: bytes, count: bitmap.bytesPerRow * bitmap.pixelsHigh),
            encode: { bitmap.representation(using: .png, properties: [:]) }
        )
    }

    /// The label each empty field shows its placeholder in. `cacheDisplay`
    /// draws the field's cell, which the screen never shows, and then that
    /// label over it: the translucent placeholder twice, as dark as typed
    /// text (macOS 27.2). A field being edited hides its label itself, and
    /// is left as it is.
    private var placeholderLabels: [CALayer] {
        fields.filter(\.stringValue.isEmpty).flatMap(\.subviews)
            .filter { !$0.isHidden && String(describing: type(of: $0)).hasSuffix("SimpleLabel") }.compactMap(\.layer)
    }

    @available(macOS 26, *)
    private static func glasses(of frame: NSView) -> [NSGlassEffectView] {
        views(in: frame).compactMap { $0 as? NSGlassEffectView }.filter { !$0.isHiddenOrHasHiddenAncestor }
    }

    /// The glass of each split view column: the sidebar's, an inspector's.
    @available(macOS 26, *)
    private static func columns(of frame: NSView) -> [NSGlassEffectView] {
        glasses(of: frame).filter { $0.superview?.superview is NSSplitView }
    }

    /// Fills each of `glasses`, which the window server composites and
    /// `cacheDisplay` leaves out, its content over it, as a focused window
    /// shows it: a split view column's, which `cacheDisplay` leaves black,
    /// with the window's background it shows through; one AppKit tints (a
    /// `.borderedProminent` toolbar button's) with its tint.
    @available(macOS 26, *)
    private func fill(_ glasses: [NSGlassEffectView], of frame: NSView, in bounds: NSRect, into bitmap: NSBitmapImageRep) {
        let columns = Self.columns(of: frame)
        NSGraphicsContext.saveGraphicsState()
        defer { NSGraphicsContext.restoreGraphicsState() }
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
        NSRect(origin: .zero, size: bounds.size).clip()
        // Frame points: the bitmap starts at `bounds`.
        NSGraphicsContext.current?.cgContext.translateBy(x: -bounds.minX, y: -bounds.minY)
        func draw(_ view: NSView, _ rect: NSRect) {
            guard let drawn = view.bitmapImageRepForCachingDisplay(in: rect) else { return }
            view.cacheDisplay(in: rect, to: drawn)
            drawn.draw(in: view.convert(rect, to: frame), from: .zero, operation: .sourceOver, fraction: 1, respectFlipped: true, hints: nil)
        }
        for glass in glasses {
            let shape = glass.convert(glass.bounds, to: frame)
            let radius = min(glass.cornerRadius, shape.height / 2, shape.width / 2)
            glass.effectiveAppearance.performAsCurrentDrawingAppearance { (glass.tintColor ?? .windowBackgroundColor).setFill() }
            NSBezierPath(roundedRect: shape, xRadius: radius, yRadius: radius).fill()
            guard let content = glass.contentView else { continue }
            // A column's vibrant layers, a mask each that the window server
            // paints through, are drawn by `Vibrancy` and left out of the
            // views' drawing, the two in turn as its layers lie.
            let documents = Canvas.views(in: content).compactMap { ($0 as? NSScrollView)?.documentView }
                // One in a view `Filters` pictures is in its picture.
                .filter { view in !view.isHiddenOrHasHiddenAncestor && !sequence(first: view, next: \.superview).contains { $0.layer?.isHidden == true } }
            let passes = columns.contains(glass) ? Vibrancy.passes(in: content, shape: shape, frame: frame) : [Vibrancy.Pass()]
            for (index, pass) in passes.enumerated() {
                NSGraphicsContext.current?.cgContext.flush()
                for layer in pass.vibrant { layer.paint(into: bitmap, covering: bounds) }
                Vibrancy.hiding(pass.hidden) {
                    // A scroll view's document is drawn by itself, where the
                    // scroll view shows it: `cacheDisplay` of a column's
                    // content leaves out its list's rows, and not its
                    // Form's (macOS 27.2). A later pass, over what the first
                    // drew, leaves each out of what holds it: a translucent
                    // layer drawn twice is darker.
                    for view in [content] + documents where view.layer?.isHidden != true {
                        let inner = index == 0 ? [] : documents.filter { $0 !== view && $0.isDescendant(of: view) }
                        Vibrancy.hiding(inner.compactMap(\.layer)) { draw(view, view === content ? view.bounds : view.visibleRect) }
                    }
                }
            }
            NSGraphicsContext.current?.cgContext.flush()
        }
    }

    /// The toolbar items over a split view column.
    @available(macOS 26, *)
    private static func itemsOverColumns(of frame: NSView) -> [NSView] {
        let covered = columns(of: frame).map { $0.convert($0.bounds, to: frame) }
        return views(in: frame).filter { viewer in
            String(describing: type(of: viewer)) == "NSToolbarItemViewer" && !viewer.isHiddenOrHasHiddenAncestor
                && covered.contains { $0.intersects(viewer.convert(viewer.bounds, to: frame)) }
        }
    }

    /// Draws each of `items`, toolbar items over a column, its symbol alone,
    /// in the label color: drawn there as a vibrant mask, white, which the
    /// window server tints.
    private func draw(_ items: [NSView], of frame: NSView, in bounds: NSRect, into bitmap: NSBitmapImageRep) {
        NSGraphicsContext.saveGraphicsState()
        defer { NSGraphicsContext.restoreGraphicsState() }
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
        NSRect(origin: .zero, size: bounds.size).clip()
        NSGraphicsContext.current?.cgContext.translateBy(x: -bounds.minX, y: -bounds.minY)
        for viewer in items {
            guard let mask = viewer.bitmapImageRepForCachingDisplay(in: viewer.bounds) else { continue }
            viewer.cacheDisplay(in: viewer.bounds, to: mask)
            let symbol = NSImage(size: viewer.bounds.size, flipped: false) { rect in
                mask.draw(in: rect)
                NSColor.labelColor.set()
                rect.fill(using: .sourceAtop)
                return true
            }
            window.effectiveAppearance.performAsCurrentDrawingAppearance {
                symbol.draw(in: viewer.convert(viewer.bounds, to: frame))
            }
        }
    }

    /// The maps the window and its sheets draw live.
    var maps: [NSView] {
        guard let kind = LiveMap.view else { return [] }
        return ([window] + sheets).compactMap(\.contentView).flatMap(Canvas.views)
            .filter { $0.isKind(of: kind) && !$0.isHiddenOrHasHiddenAncestor && !$0.visibleRect.isEmpty }
    }

    /// Keeps each map drawing from when it is drawn, captured or not: out of
    /// sight, as this window always is, MapKit drops a map's tiles after 5 s
    /// (macOS 27.2), and a live session's would then show an empty box.
    private func keepMapsDrawing() {
        for map in maps where map.responds(to: NSSelectorFromString("setContinueToRenderWhenOccluded:")) {
            map.setValue(true, forKey: "continueToRenderWhenOccluded")
        }
    }

    /// `view`'s own picture, whatever is drawn over it.
    func picture(_ view: NSView) -> Data? {
        guard let bitmap = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { return nil }
        view.cacheDisplay(in: view.bounds, to: bitmap)
        return bitmap.representation(using: .png, properties: [:])
    }

    /// Draws the balloon of each marker on the window's maps, which
    /// `cacheDisplay` leaves out, its title drawn (macOS 27.2).
    private func drawMarkers(of frame: NSView, in bounds: NSRect, into bitmap: NSBitmapImageRep) {
        guard LiveMap.view != nil, let context = NSGraphicsContext(bitmapImageRep: bitmap)?.cgContext else { return }
        for balloon in Canvas.views(in: frame) where String(describing: type(of: balloon)) == "MKMarkerBalloonView" && !balloon.isHiddenOrHasHiddenAncestor {
            guard let map = sequence(first: balloon, next: \.superview).first(where: { $0.isKind(of: LiveMap.view!) }) else { continue }
            let shape = balloon.convert(balloon.bounds, to: frame)
            context.saveGState()
            context.translateBy(x: -bounds.minX, y: -bounds.minY)
            context.clip(to: map.convert(map.visibleRect, to: frame))
            context.translateBy(x: shape.minX, y: shape.maxY)
            context.scaleBy(x: 1, y: -1)
            balloon.layer?.render(in: context)
            context.restoreGState()
        }
        context.flush()
    }

    /// `view` and every view under it.
    static func views(in view: NSView) -> [NSView] { [view] + view.subviews.flatMap(views) }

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

    /// None here: a capture draws the Mac's sidebar glass as the window's
    /// background, a color a token can name.
    var glass: Glass? { nil }

    /// What is presented over the window that `png` does not draw, each
    /// named (`an alert`), and what it draws without an effect the screen
    /// gives it (`Filters.undrawn`): its capture shows the window without it.
    var undrawn: [String] {
        presented.filter { !Canvas.isSheet($0) }.map { $0 is NSPanel && String(describing: type(of: $0)).contains("Alert") ? "an alert" : "a window (\(type(of: $0)))" }
            + Filters.undrawn(in: ([window] + sheets).compactMap(\.contentView))
    }

    /// None: the Mac does not tell an element drawn with a label and no
    /// role, which SwiftUI may make a group, from one it leaves out.
    var roleless: [String]? { nil }

    /// The layers a `TextRenderer` draws the texts last `found` in.
    private var rendered: [CALayer] = []

    /// Whether the window's title bar is clear, or in a color the content gave
    /// it; nil where this macOS's SwiftUI does not tell what was asked.
    var barCleared: Bool? { window.titlebarAppearsTransparent ? true : toolbar.told ? false : nil }

    /// Where the window's title bar ends, in points from the window's top,
    /// its toolbar in it where it has one.
    var barFoot: Int? { Int((window.frame.height - window.contentLayoutRect.maxY).rounded()) }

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
        beApp()
        return drawnWindows.flatMap { _, elements, inScene in elements.flatMap { Accessibility.identified(under: $0) }.map { ($0.id, $0.element, inScene) } }.map { id, element, inScene in
            let role = Accessibility.string(element, "Role") ?? ""
            let field = role == "AXTextField" || role == "AXTextArea"
            // Screen points, from the bottom left, made the scene's.
            let frame = Accessibility.frame(element).map(inScene)
            return Reading(
                id: id, element: element, button: role == "AXButton", field: field,
                secure: Accessibility.string(element, "Subrole") == "AXSecureTextField",
                disabled: Accessibility.flag(element, "Enabled") == false, selected: Accessibility.selected(element),
                label: Accessibility.label(element), shown: Accessibility.value(element), frame: frame
            )
        }
    }

    /// The evidence's roles of AppKit's accessibility roles that need no
    /// more than the role to tell.
    private static let roles: [String: String] = [
        "AXButton": "button", "AXTextField": "text_field", "AXTextArea": "text_field", "AXStaticText": "text",
        "AXHeading": "text", "AXImage": "image", "AXCheckBox": "toggle", "AXSwitch": "toggle", "AXLink": "link",
        "AXSlider": "slider", "AXPopUpButton": "picker", "AXDateTimeArea": "picker", "AXMenuButton": "menu", "AXRadioButton": "radio",
        "AXToolbar": "toolbar", "AXGroup": "container", "AXScrollArea": "container",
        "AXBusyIndicator": "progress", "AXProgressIndicator": "progress",
    ]

    /// Every element of the window, its toolbar among them, and of each
    /// sheet drawn over it, framed where it is drawn, as the evidence reads
    /// it: text the toolbar holds its title, a heading; the toolbar
    /// item SwiftUI's navigation stack adds `back`; the first pane of a
    /// split view beside another the `sidebar`; each row of a grouped
    /// Form's section a `container` in the section's.
    func found() -> [Found] {
        beApp()
        let scene = window.frame
        var found: [Found] = []
        rendered = []
        // What SwiftUI draws in the window being walked, in screen points,
        // and its texts.
        var drawn: [(frame: NSRect, layer: CALayer)] = [], texts = drawn
        // `control`: the stock control `element` is a part of, if any;
        // `rows`: the rows its window's Forms draw.
        // `indicators`: the spinners and bars AppKit draws in it.
        func walk(_ element: NSObject, _ inScene: @escaping (NSRect) -> CGRect, rows: [NSRect], indicators: [NSRect], scrolls: [ObjectIdentifier] = [], port: CGRect = .infinite, of control: NSObject? = nil) {
            let role = Accessibility.string(element, "Role") ?? ""
            let children = Accessibility.children(element)
            if role == "AXSplitGroup", let first = children.first,
               children.contains(where: { Accessibility.string($0, "Role") == "AXSplitter" }),
               let pane = Accessibility.frame(first).map(inScene), pane.width < scene.width {
                found.append(Found(id: nil, role: "sidebar", frame: pane))
            }
            // A chart is one element whatever it draws, its marks its own:
            // its label and its value the app's, as VoiceOver reads them.
            if role == "AXUnknown" || role == "AXGroup", Evidence.isChart(element, leaf: children.isEmpty), let frame = Canvas.drawnFrame(element).map(inScene) {
                found.append(Found(
                    id: Accessibility.string(element, "Identifier"), role: "chart", label: Accessibility.label(element),
                    value: Accessibility.string(element, "ValueDescription"), frame: frame, scrolls: scrolls, port: port
                ))
                return
            }
            // SwiftUI gives a `Gauge`, and a drawing the app gives a value,
            // no role (macOS 27.2), nor one that is adjusted, which is read
            // as iOS reads its trait.
            let unsaidRole = role != "AXUnknown" ? nil : Accessibility.adjusts(element) ? "slider"
                : Accessibility.attribute(element, "Value") != nil || Accessibility.value(element) != nil ? "progress" : nil
            if var mapped = Canvas.roles[role] ?? unsaidRole, let frame = Canvas.drawnFrame(element).map(inScene) {
                if mapped == "button", Canvas.isBack(element) { mapped = "back" }
                // AppKit's radio buttons too, told by their subrole: a
                // `TabView`'s tab and a segmented control's segment (macOS
                // 27.2).
                if mapped == "radio", ["AXTabButton", "AXSegment"].contains(Accessibility.string(element, "Subrole")) { mapped = "tab" }
                let value = Canvas.date(element) ?? Accessibility.value(element)
                    ?? (mapped == "progress" && role != "AXBusyIndicator" ? share(element) : nil)
                // A text is named by itself: the label titling a
                // `LabeledContent`'s value is a text of its own. A part is
                // named as its control: a scroller, which no app names, by
                // its role (`scroll bar`), as VoiceOver reads it.
                let label = control.map { Accessibility.name($0) ?? Accessibility.string($0, "RoleDescription") }
                    ?? (mapped == "text" ? Accessibility.label(element) : Accessibility.name(element))
                // SwiftUI gives a text's words as its value, or as its label
                // where it has a value of its own, a `.badge`'s number
                // (macOS 27.2).
                let text = Evidence.text(role: mapped, input: value, label: mapped == "text" ? label ?? value : label)
                let unsaid = mapped == "text_field" || mapped == "text" && value == text
                let acted = !["text", "image", "container", "toolbar", "progress"].contains(mapped)
                // A control's drawn texts, not a container's, which may hold
                // every one of the window.
                let typeset = Accessibility.typeset(element, text: text) {
                    guard acted, let frame = Accessibility.frame(element)?.insetBy(dx: -1, dy: -1) else { return [] }
                    return texts.filter { frame.contains($0.frame) }.flatMap { DrawnFonts.of($0.layer) }
                }
                let around = Accessibility.frame(element) ?? .null
                let own = mapped == "text" ? Drawings.rendered(in: around, joining: typeset.words.map { Evidence.pieces(of: $0).count } ?? 1, of: drawn) : (layers: [], box: nil)
                rendered += own.layers
                let set = AppLanguage.asDrawn(typeset.words, in: locale, by: texts.filter { !Evidence.own([$0.frame], in: around).isEmpty }.map(\.layer) + own.layers)
                let title = mapped == "text" ? Canvas.cutTitle(element, typeset.words) : (ended: false, edge: nil)
                let misfit = Evidence.misfit(role: mapped, set.words, prompt: false, in: CGSize(width: frame.width, height: own.box?.height ?? frame.height))
                found.append(Found(
                    id: mapped == "back" ? nil : Accessibility.string(element, "Identifier"), role: mapped,
                    label: label ?? (mapped == "text" ? text : nil), text: text,
                    value: unsaid ? nil : value.flatMap { $0.isEmpty ? nil : $0 }, frame: frame,
                    enabled: !acted || Canvas.enabled(element, of: control), heading: role == "AXHeading",
                    selected: acted && Accessibility.selected(element), part: control != nil || Canvas.ofTable(element),
                    multiline: mapped == "text_field" && Canvas.multiline(element),
                    cut: title.edge,
                    // Broken inside a word, as on iOS (`Evidence.misfit`).
                    broken: misfit.broken,
                    // The sidebar sets each text of a row to one line. Of a
                    // label joining texts of several fonts (a question, its
                    // year and its wrapped answer, combined), which line
                    // each draws is not said: none is held to the widest's.
                    overflows: misfit.overflows || title.ended, drawnCut: set.cut || title.ended, needs: Canvas.oneFont(typeset.words) ? misfit.needs : nil, wraps: misfit.wraps, drawnTexts: misfit.drawnTexts, joined: set.words.map(Evidence.pieces) ?? [],
                    rowOfLines: mapped != "text" && Accessibility.fillsARow(element),
                    hit: acted ? Accessibility.selectingRow(element).map(inScene) : nil,
                    symbol: mapped == "button" && control == nil ? Accessibility.frame(element).flatMap { Drawings.symbol(in: $0, of: drawn) }.map(inScene) : nil,
                    font: typeset.font?.drawing(typeset.words), largest: typeset.largest,
                    indicator: mapped == "progress" ? indicators.map(inScene).first { Evidence.holds(frame, $0) } : nil,
                    words: own.box.map(inScene) ?? Canvas.words(of: element, in: frame), scrolls: scrolls, port: port
                ))
                if role == "AXGroup", let section = Accessibility.frame(element) {
                    found += Canvas.rows(of: section, among: rows).map { Found(id: nil, role: "container", frame: inScene($0), row: true, port: port) }
                }
            }
            // One control, its arrows and its calendar the system's.
            if role == "AXDateTimeArea" { return }
            let stock = Canvas.stockControls.contains(role) ? element : control
            let inner = role == "AXScrollArea" ? scrolls + [ObjectIdentifier(element)] : scrolls
            let open = role == "AXScrollArea" ? Canvas.port(of: element).map { port.intersection(inScene($0)) } ?? port : port
            for child in children where !Canvas.repeats(child, element) { walk(child, inScene, rows: rows, indicators: indicators, scrolls: inner, port: open, of: stock) }
        }
        for (window, elements, inScene) in drawnWindows {
            // SwiftUI lays a view over each of a grouped Form's rows for its
            // focus ring, as wide as its section, its separator shown or not;
            // a control's own ring is among them. The rows are no
            // accessibility elements (macOS 27.2).
            let rows = Canvas.shown(in: window) { String(describing: type(of: $0)) == "_FocusRingView" }
            let indicators = Canvas.shown(in: window) { $0 is NSProgressIndicator }
            drawn = Canvas.drawn(in: window)
            texts = drawn.filter { Drawings.drawsWords($0.layer) }
            for element in elements { walk(element, inScene, rows: rows, indicators: indicators) }
            // What a sheet is drawn over is none of what the capture shows,
            // as its words are none of `drawings`.
            if window === self.window, let inScene = drawnWindows.first?.inScene {
                found = Evidence.hiding(found, under: sheets.map { inScene(self.window.convertToScreen(placement(of: $0))) })
            }
        }
        return Evidence.titled(found)
    }

    /// Whether AppKit ends the window's title `element` in an ellipsis, as
    /// its field says: its accessibility frame is as tall as the bar, in
    /// which no one line is told. And the edge past which a view of the
    /// title bar cuts the glyphs of `words`, its own, by more than a point:
    /// AppKit gives a title the line of the app's language, lower than the
    /// letters of some others (Burmese in an English app), and no room past
    /// the line's ends, where Nastaliq's first گ has its stroke (macOS
    /// 27.3). Neither for any other element.
    private static func cutTitle(_ element: NSObject, _ words: NSAttributedString?) -> (ended: Bool, edge: String?) {
        guard let words, let field = (Accessibility.real(element) as? NSCell)?.controlView as? NSTextField else { return (false, nil) }
        let line = CTLineCreateWithAttributedString(words)
        let glyphs = CTLineGetBoundsWithOptions(line, .useGlyphPathBounds), width = CTLineGetTypographicBounds(line, nil, nil, nil)
        let baseline = field.firstBaselineOffsetFromTop
        // The field is as wide as its line and its insets, or ends the line in
        // an ellipsis: these are not then the glyphs drawn.
        let whole = field.cell?.expansionFrame(withFrame: field.bounds, in: field).isEmpty != false, start = field.bounds.midX - width / 2
        let ended = !whole && [.byTruncatingHead, .byTruncatingMiddle, .byTruncatingTail].contains(field.lineBreakMode)
        let edge: String? = sequence(first: field, next: \.superview).filter(\.clipsToBounds).lazy.compactMap { room in
            // The field is flipped: down is more.
            let shown = field.convert(room.bounds, from: room)
            if baseline - glyphs.minY > shown.maxY + 1 { return "bottom" }
            if baseline - glyphs.maxY < shown.minY - 1 { return "top" }
            guard whole else { return nil }
            if start + glyphs.minX < shown.minX - 1 { return "left" }
            return start + glyphs.maxX > shown.maxX + 1 ? "right" : nil
        }.first
        return (ended, edge)
    }

    /// The screen frame the scroll area `element` shows its content in: its
    /// view's, the part under a bar among it, which its accessibility frame
    /// leaves out, and none under a column (`room`); for one made not to
    /// clip (`.scrollClipDisabled()`), which draws past itself, that room
    /// alone.
    private static func port(of element: NSObject) -> NSRect? {
        guard let scroll = element as? NSScrollView, let window = scroll.window else { return Accessibility.frame(element) }
        let room = Canvas.room(of: scroll)
        guard scroll.contentView.clipsToBounds else { return room }
        let own = window.convertToScreen(scroll.convert(scroll.bounds, to: nil))
        return room.map(own.intersection) ?? own
    }

    /// The screen frame of what no column leaves covered of the split view's
    /// pane `view` is in: a split view lays its content pane on under an
    /// inspector's column and a sidebar's, and a scroll view in it, inset by
    /// them, runs on there. Read of the columns' frames, not of the scroll
    /// view's insets, which hold the app's own content margins too, where
    /// its content shows. Nil where no column lies over it.
    private static func room(of view: NSView) -> NSRect? {
        var room: NSRect?
        for split in sequence(first: view, next: \.superview).compactMap({ $0 as? NSSplitView }) where split.isVertical {
            guard let pane = split.arrangedSubviews.first(where: view.isDescendant) else { continue }
            var (left, right) = (pane.frame.minX, pane.frame.maxX)
            for column in split.arrangedSubviews where column !== pane && !split.isSubviewCollapsed(column) && column.frame.width < pane.frame.width {
                if column.frame.minX <= pane.frame.minX { left = max(left, column.frame.maxX) }
                if column.frame.maxX >= pane.frame.maxX { right = min(right, column.frame.minX) }
            }
            guard left > pane.frame.minX || right < pane.frame.maxX, let window = split.window else { continue }
            let open = NSRect(x: left, y: pane.frame.minY, width: max(0, right - left), height: pane.frame.height)
            let shown = window.convertToScreen(split.convert(open, to: nil))
            room = room?.intersection(shown) ?? shown
        }
        return room
    }

    /// Where the window, and each sheet drawn over it, draws its pictures and
    /// its words, in the scene's points: no words a sheet covers.
    var drawings: Drawings {
        drawnWindows.reduce(into: Drawings()) { all, drawn in
            let (window, _, inScene) = drawn
            guard let content = window.contentView else { return }
            let frame = content.superview ?? content
            guard let layer = frame.layer else { return }
            let own = Drawings(under: layer, rendered: rendered) { inScene(window.convertToScreen(frame.convert(frame.convertFromLayer($0), to: nil))) }
            let area = inScene(window.convertToScreen(content.convert(content.bounds, to: nil)))
            all.texts = all.texts.filter { !area.intersects($0.shown) }
            all.covered = all.covered.filter { !area.intersects($0) }
            all.behind = all.behind.filter { !area.intersects($0.box) }
            all.overlaps = all.overlaps.filter { !area.intersects($0.first.shown) && !area.intersects($0.second.shown) }
            all.under = all.under.filter { !area.intersects($0.words.shown) }
            all = all.then(own)
        }
    }

    /// Whether the texts `words` joins (`Evidence.pieces`) are set in one
    /// font: each its smallest run's.
    static func oneFont(_ words: NSAttributedString?) -> Bool {
        let fonts = (words.map(Evidence.pieces) ?? []).map { piece in
            var fonts: [NSFont] = []
            piece.enumerateAttribute(.font, in: NSRange(location: 0, length: piece.length)) { font, _, _ in (font as? NSFont).map { fonts.append($0) } }
            return TextFont.least(fonts.map { TextFont(name: $0.fontName, points: $0.pointSize) })
        }
        return !fonts.contains { $0 != fonts.first }
    }

    /// Each layer SwiftUI draws in `window`, with its screen frame.
    private static func drawn(in window: NSWindow) -> [(frame: NSRect, layer: CALayer)] {
        guard let content = window.contentView else { return [] }
        let frame = content.superview ?? content
        guard let root = frame.layer else { return [] }
        func walk(_ layer: CALayer) -> [(NSRect, CALayer)] {
            let here = Drawings.drawsWords(layer) || Drawings.isSwiftUIs(layer)
                ? [(window.convertToScreen(frame.convert(frame.convertFromLayer(layer.convert(layer.bounds, to: root)), to: nil)), layer)] : []
            return here + (layer.sublayers ?? []).flatMap(walk)
        }
        return walk(root)
    }

    /// The screen frames of the views shown in `window` that are `wanted`.
    private static func shown(in window: NSWindow, _ wanted: (NSView) -> Bool) -> [NSRect] {
        guard let content = window.contentView else { return [] }
        return views(in: content).filter { wanted($0) && !$0.isHiddenOrHasHiddenAncestor }
            .map { window.convertToScreen($0.convert($0.bounds, to: nil)) }
    }

    /// How far `element`'s value is from its least to its most, in percent,
    /// as iOS words it; nil where it has no such number.
    private func share(_ element: NSObject) -> String? {
        func number(_ name: String) -> Double? { (Accessibility.attribute(element, name) as? NSNumber)?.doubleValue }
        guard let value = number("Value"), let least = number("MinValue"), let most = number("MaxValue"), most > least else { return nil }
        return ((value - least) / (most - least)).formatted(.percent.precision(.fractionLength(0)).locale(locale))
    }

    /// Those of `rows` a Form's `section` is made of, from its top: each as
    /// wide as it and touching the next. None for a section of one row,
    /// which is its row.
    private static func rows(of section: NSRect, among rows: [NSRect]) -> [NSRect] {
        let own = rows.filter { abs($0.width - section.width) < 1 && section.insetBy(dx: -1, dy: -1).contains($0) }.sorted { $0.maxY > $1.maxY }
        let touching = zip(own, own.dropFirst()).allSatisfy { abs($0.minY - $1.maxY) < 1 }
        return own.count > 1 && touching ? own : []
    }

    /// Whether `child` is the text its parent `element` already is: SwiftUI
    /// hosts a `LabeledContent`'s value in a selectable text of AppKit's,
    /// and both are elements (macOS 27.2).
    private static func repeats(_ child: NSObject, _ element: NSObject) -> Bool {
        func said(_ text: NSObject) -> String? { Accessibility.string(text, "Role") == "AXStaticText" ? Accessibility.string(text, "Value") : nil }
        return said(element).map { $0 == said(child) } ?? false
    }

    /// Whether the field `element` holds several lines: a text view, as a
    /// `TextEditor` is, or a cell that wraps its text, as a `TextField` of a
    /// vertical axis does and a one-line one does not, whatever its text and
    /// the frame around it (macOS 27.2).
    private static func multiline(_ element: NSObject) -> Bool {
        if element is NSTextView { return true }
        guard let cell = element as? NSTextFieldCell else { return false }
        return cell.wraps && (cell.controlView as? NSTextField)?.maximumNumberOfLines != 1
    }

    /// What a `DatePicker` shows, its date, its time or both, in its own
    /// locale; nil for any other element.
    private static func date(_ element: NSObject) -> String? {
        guard let picker = element as? NSDatePickerCell else { return nil }
        let format = DateFormatter()
        format.locale = picker.locale ?? .current
        format.calendar = picker.calendar ?? format.locale.calendar
        format.timeZone = picker.timeZone ?? .current
        format.dateStyle = picker.datePickerElements.contains(.yearMonth) ? .medium : .none
        format.timeStyle = picker.datePickerElements.contains(.hourMinute) ? .short : .none
        return format.string(from: picker.dateValue)
    }

    /// Where `element`, drawn in `frame`, draws its words, as `Found.words`:
    /// a switch nowhere, its label being a text of its own, nor a calendar
    /// any the app sets; a `DatePicker`'s field between the round ends of
    /// its border, 5 pt each (macOS 27.2), which are as tall and wide as
    /// words are and fainter.
    private static func words(of element: NSObject, in frame: CGRect) -> CGRect? {
        if Accessibility.string(element, "Subrole") == "AXSwitch" { return .null }
        guard let picker = element as? NSDatePickerCell else { return nil }
        return picker.datePickerStyle == .clockAndCalendar ? .null : frame.insetBy(dx: 6, dy: 0)
    }

    /// AppKit's stock controls whose parts are elements of their own (a
    /// stepper's arrows, a scroller's arrows and pages): each part is read
    /// as its control's, named as it is.
    private static let stockControls: Set<String> = ["AXIncrementor", "AXScrollBar"]

    /// Whether `element` is what a SwiftUI `Table` lays out itself: its
    /// header, or the view AppKit's table hosts a cell's content in, the one
    /// child of its `AXCell`. A `List` hosts its rows so too, but their
    /// elements are its cells' own, with no group between (macOS 27.2).
    private static func ofTable(_ element: NSObject) -> Bool {
        if element is NSTableHeaderView { return true }
        return element is NSView && Accessibility.string(element, "Subrole") == "AXHostingView"
            && (Accessibility.attribute(element, "Parent") as? NSObject).flatMap { Accessibility.string($0, "Role") } == "AXCell"
    }

    /// Whether `element`, a part of `control` if it is one, is enabled. A
    /// stepper's arrow carries no `AXEnabled` of its own (AppKit's
    /// `NSAccessibilityStepperArrowButton`, on macOS 27.2): it is enabled
    /// when its stepper is and the stepper's value is short of the bound
    /// the arrow moves it toward.
    private static func enabled(_ element: NSObject, of control: NSObject?) -> Bool {
        let toward = ["AXIncrementArrow": "MaxValue", "AXDecrementArrow": "MinValue"]
        guard let control, let bound = Accessibility.string(element, "Subrole").flatMap({ toward[$0] }),
              let value = (Accessibility.attribute(control, "Value") as? NSNumber)?.doubleValue,
              let limit = (Accessibility.attribute(control, bound) as? NSNumber)?.doubleValue
        else { return Accessibility.flag(element, "Enabled") != false }
        return Accessibility.flag(control, "Enabled") != false && (bound == "MaxValue" ? value < limit : value > limit)
    }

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
    /// action runs, or with none its list selects the row it is in, as a
    /// click there does. False when neither took it. A toolbar's item runs
    /// its action and answers that it did not (macOS 27.2).
    func press(_ element: NSObject) -> Bool {
        Accessibility.press(element) || Accessibility.select(rowOf: element)
            || Canvas.toolbarItem(element) != nil && Accessibility.string(element, "Role") != "AXStaticText"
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

    /// What each scroll view of the windows drawn leaves out of the frame,
    /// never a text view's lines.
    var left: [Beyond.Left] {
        drawnWindows.flatMap { window, _, inScene in
            (window.contentView.map(Canvas.views) ?? []).compactMap { view -> Beyond.Left? in
                guard let scroll = view as? NSScrollView, !scroll.isHiddenOrHasHiddenAncestor,
                      let content = scroll.documentView, !(content is NSTextView) else { return nil }
                let shown = scroll.contentView.bounds, inset = scroll.contentView.contentInsets
                let top = shown.minY + inset.top - content.frame.minY, bottom = content.frame.maxY - shown.maxY + inset.bottom
                let (above, below) = scroll.contentView.isFlipped ? (top, bottom) : (bottom, top)
                let left = shown.minX + inset.left - content.frame.minX, right = content.frame.maxX - shown.maxX + inset.right
                return Beyond.Left(shown: inScene(window.convertToScreen(scroll.convert(scroll.bounds, to: nil))), above: above, below: below,
                                   left: left, right: right)
            }
        }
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

    /// Every AppKit field of the windows drawn: their frame views', as the
    /// toolbar's fields are outside the content view.
    private var fields: [NSTextField] {
        drawnWindows.compactMap { $0.window.contentView?.superview ?? $0.window.contentView }
            .flatMap(Canvas.views).compactMap { $0 as? NSTextField }
    }

    /// The editable AppKit field drawn where `frame` (screen points, of the
    /// field's own window: the host window's or a sheet's) is.
    private func textField(at frame: NSRect?) -> NSTextField? {
        guard let frame else { return nil }
        return fields.filter(\.isEditable).first { field in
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

    /// The runtime the iOS host's app reports when it runs on this Mac,
    /// known before it does: the iOS this macOS runs iOS apps as, on an
    /// iPad's idiom (docs/adr/0017-ios-host.md).
    @MainActor static func iOSAppOnThisMac() throws -> HostRuntime {
        let file = URL(fileURLWithPath: "/System/Library/CoreServices/SystemVersion.plist")
        let system = try PropertyListSerialization.propertyList(from: Data(contentsOf: file), format: nil) as? [String: Any]
        guard let version = system?["iOSSupportVersion"] as? String else {
            throw HostError.refused("\(file.path) names no iOSSupportVersion: this Mac runs no iOS app")
        }
        var runtime = current
        (runtime.system, runtime.iOSAppOnMac, runtime.idiom) = ("iPadOS \(version)", true, "pad")
        return runtime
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

    /// The variant whose direction and language this window alone is laid
    /// out in.
    var variant: Variant?
    private var direction: LayoutDirection { variant?.layoutDirection ?? .leftToRight }
    override func updateConstraintsIfNeeded() { asApp { super.updateConstraintsIfNeeded() } }
    override func layoutIfNeeded() { asApp { super.layoutIfNeeded() } }
    override func displayIfNeeded() { asApp { super.displayIfNeeded() } }
    private func asApp(_ body: () -> Void) {
        guard let variant else { return body() }
        AppDirection.using(direction) { AppLanguage.using(Locale(identifier: variant.locale), body) }
    }

    // The space the toolbar leaves for the window's buttons, 18 points even
    // with none. AppKit puts the leading one on the right only on a Mac set
    // to a right-to-left language, read once as the process starts: swapped
    // here, a right-to-left variant has its bar as that Mac draws it.
    @objc(_toolbarLeadingSpace) var toolbarLeadingSpace: Double { space(direction == .rightToLeft ? "Trailing" : "Leading") }
    @objc(_toolbarTrailingSpace) var toolbarTrailingSpace: Double { space(direction == .rightToLeft ? "Leading" : "Trailing") }

    /// `NSWindow`'s own answer for the toolbar's space on `side`.
    private func space(_ side: String) -> Double {
        let selector = NSSelectorFromString("_toolbar\(side)Space")
        guard let own = class_getInstanceMethod(NSWindow.self, selector) else { return 0 }
        return unsafeBitCast(method_getImplementation(own), to: (@convention(c) (AnyObject, Selector) -> Double).self)(self, selector)
    }

    /// The selectors a window answers `true` to, to draw as the active one.
    private static let active = ["isKeyWindow", "isMainWindow", "canBecomeKeyWindow", "hasKeyAppearance", "hasMainAppearance"]
    /// The windows `drawActive` made draw as the active one, and the classes
    /// it taught to.
    private static let drawnActive = NSHashTable<NSWindow>.weakObjects()
    private static var taught: Set<ObjectIdentifier> = []

    /// Makes a window SwiftUI made (a sheet's) draw as the active one, as a
    /// host window does: a sheet of a focused window is key on the Mac, and
    /// SwiftUI draws its default and `.borderedProminent` buttons filled with
    /// the accent only then, grey like Cancel otherwise (ADR 0021). Its
    /// class is SwiftUI's, which no runtime subclass may stand in for (Swift's
    /// casts refuse one), so the class itself is taught `active`, once: true
    /// for a window marked here, its own answer for any other. The window is
    /// then told it became key, which SwiftUI redraws on.
    static func drawActive(_ window: NSWindow) {
        guard !drawnActive.contains(window), let base = object_getClass(window) else { return }
        if !taught.contains(ObjectIdentifier(base)) {
            taught.insert(ObjectIdentifier(base))
            typealias Answer = @convention(c) (AnyObject, Selector) -> Bool
            for name in active {
                let selector = NSSelectorFromString(name)
                let own: Answer? = class_respondsToSelector(base, selector)
                    ? unsafeBitCast(class_getMethodImplementation(base, selector), to: Answer.self) : nil
                let answer: @convention(block) (AnyObject) -> Bool = { window in
                    (window as? NSWindow).map(drawnActive.contains) == true || own?(window, selector) == true
                }
                class_replaceMethod(base, selector, imp_implementationWithBlock(answer), "B@:")
            }
        }
        drawnActive.add(window)
        NotificationCenter.default.post(name: NSWindow.didBecomeMainNotification, object: window)
        NotificationCenter.default.post(name: NSWindow.didBecomeKeyNotification, object: window)
        window.contentView?.needsDisplay = true
    }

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
