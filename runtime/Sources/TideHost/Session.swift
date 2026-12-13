import AppKit
import CryptoKit
import Foundation
import TideScene

/// One client's view of the prototype: its own run, presentation, variant
/// and window. Nothing is shared between sessions but the loaded library,
/// so closing one leaves the others as they were.
@MainActor
public final class Session {
    public let id: String
    /// The prototype whose library draws it.
    public let prototype: String
    public private(set) var scenario: String
    public private(set) var run: JSONValue
    public private(set) var screen: String
    public private(set) var semantics: [SemanticItem]
    public private(set) var presentation = Presentation()
    public private(set) var variant: Variant
    let window: NSWindow
    private var view: NSView?
    /// Whether the whole window, its title bar and toolbar among it, is the
    /// variant's size, as a device's screen holds its bars: a store
    /// screenshot's. Otherwise the view is, and the bars are drawn above it.
    private let whole: Bool
    /// The points the bars take, which a `whole` window draws its view that
    /// much shorter by: measured on each draw.
    private var bars: Double = 0

    /// The platform this host renders, and it alone (ADR 0002).
    public static let host = HostPlatform.macOS

    init(id: String, prototype: String, scenario: String, variant: Variant, reply: ModuleReply, whole: Bool = false) throws {
        try Session.admit(variant)
        self.id = id
        self.prototype = prototype
        self.scenario = scenario
        self.variant = variant
        self.whole = whole
        (run, screen, semantics) = try Session.read(reply)
        window = HostWindow(
            contentRect: NSRect(x: -20_000, y: -20_000, width: variant.width, height: variant.height),
            styleMask: [.titled, .fullSizeContentView], backing: .buffered, defer: false
        )
        window.isReleasedWhenClosed = false
        window.appearance = NSAppearance(named: variant.dark ? .darkAqua : .aqua)
    }

    /// Takes the prototype's reply as this session's run.
    func take(_ reply: ModuleReply, scenario: String? = nil) throws {
        (run, screen, semantics) = try Session.read(reply)
        if let scenario { self.scenario = scenario }
    }

    func present(_ presentation: Presentation) { self.presentation = presentation }

    /// Refuses a variant this host may not draw: no session is ever in one.
    static func admit(_ variant: Variant) throws {
        if let why = variant.refusal(on: host) { throw HostError.refused(why) }
    }

    func show(_ variant: Variant) throws {
        try Session.admit(variant)
        self.variant = variant
        window.appearance = NSAppearance(named: variant.dark ? .darkAqua : .aqua)
        window.setContentSize(NSSize(width: variant.width, height: variant.height))
    }

    /// Draws the run with `module`, until the frame is complete. A new
    /// library draws into a new view: `fresh` after a reload. A `whole`
    /// window is drawn again with its view shorter by the bars it measured,
    /// and refused unless it is then the variant's size.
    func draw(_ module: LoadedModule, fresh: Bool = false) throws {
        let frame = try drawOnce(module, fresh: fresh)
        guard whole, frame.bounds.height != variant.height else { return }
        bars = frame.bounds.height - (variant.height - bars)
        window.setContentSize(NSSize(width: variant.width, height: variant.height))
        let redrawn = try drawOnce(module, fresh: false)
        guard redrawn.bounds.size == NSSize(width: variant.width, height: variant.height) else {
            throw HostError.refused("the window of \(scenario) is \(redrawn.bounds.size), not \(variant.id)'s \(variant.width)x\(variant.height) points")
        }
    }

    private func drawOnce(_ module: LoadedModule, fresh: Bool) throws -> NSView {
        var drawing = variant
        drawing.height -= bars
        let drawn = try module.render(RenderRequest(run: run, presentation: presentation, variant: drawing), into: fresh ? nil : view)
        let new = drawn !== view
        if new {
            view = drawn
            window.contentView = drawn
        }
        // A turn of the run loop lets SwiftUI apply the change and run its
        // onAppear and onChange (focus, scroll); then the frame is laid out
        // and drawn. A new view takes a second pass: the toolbar's inset
        // reaches its content only after its first layout.
        let frame = window.contentView?.superview ?? drawn
        for _ in 0..<(new ? 2 : 1) {
            RunLoop.main.run(mode: .default, before: Date().addingTimeInterval(0))
            frame.layoutSubtreeIfNeeded()
            frame.display()
        }
        return frame
    }

    /// The window as drawn, or the part of it `rect` (scene points) covers,
    /// as a PNG at `scale` pixels a point, in memory: a frame is written
    /// nowhere unless a capture asks (ADR 0004). `opaque`, on the window's
    /// background and without an alpha channel, as App Store Connect takes a
    /// screenshot.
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

    /// The window as drawn, written to `path` as a PNG at `scale`, `opaque`
    /// as `png` draws it.
    /// Refused, writing nothing, unless the frame is the variant's width
    /// (and, opaque, its height) times `scale` and drawn in its appearance.
    func capture(to path: URL, revision: String, scale: Int = 2, opaque: Bool = false) throws -> Capture {
        try Session.admit(variant)
        let (png, width, height) = try png(scale: scale, opaque: opaque)
        let (wide, high) = (Int(variant.width) * scale, Int(variant.height) * scale)
        guard width == wide, opaque ? height == high : height >= high else {
            throw HostError.refused("the frame of \(scenario) is \(width)x\(height) pixels, not \(variant.id)'s \(wide)x\(high) at \(scale)x: nothing is cropped or scaled into a variant")
        }
        let dark = window.effectiveAppearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
        guard dark == variant.dark else {
            throw HostError.refused("the frame of \(scenario) was drawn \(dark ? "dark" : "light"), not as \(variant.id) asks")
        }
        try FileManager.default.createDirectory(at: path.deletingLastPathComponent(), withIntermediateDirectories: true)
        try png.write(to: path, options: .atomic)
        return Capture(
            path: path.path,
            sha256: SHA256.hash(data: png).map { String(format: "%02x", $0) }.joined(),
            width: width, height: height, scale: scale,
            session: id, scenario: scenario, screen: screen, variant: variant.id,
            platform: variant.platform, host: Session.host.rawValue,
            presentation: presentation, revision: revision, semantics: semantics,
            approximations: Capture.hostApproximations
        )
    }

    func close() {
        window.contentView = nil
        view = nil
        window.close()
    }

    /// What a client sees of the session.
    public var summary: SessionSummary {
        SessionSummary(id: id, prototype: prototype, scenario: scenario, screen: screen, variant: variant.id, presentation: presentation, semantics: semantics, run: run)
    }

    private static func read(_ reply: ModuleReply) throws -> (JSONValue, String, [SemanticItem]) {
        if let error = reply.error { throw HostError.refused(error) }
        guard let run = reply.run, let screen = reply.screen else { throw HostError.refused("the library answered no run") }
        return (run, screen, reply.semantics ?? [])
    }
}

/// A session, as a client reads it.
public struct SessionSummary: Codable, Equatable {
    public var id: String
    public var prototype: String
    public var scenario: String
    public var screen: String
    public var variant: String
    public var presentation: Presentation
    public var semantics: [SemanticItem]
    public var run: JSONValue
}

/// A frame written to a file, with everything it is evidence of
/// (ADR 0005: screen, state, variant, digest and source revision).
public struct Capture: Codable, Equatable {
    public var path: String
    public var sha256: String
    public var width: Int
    public var height: Int
    public var scale: Int
    public var session: String
    public var scenario: String
    public var screen: String
    public var variant: String
    /// The variant's device, as `Variant.platform` names it.
    public var platform: String
    /// The host that rendered it: provenance, judged against the platform
    /// (ADR 0014). A mobile capture the macOS host drew is never evidence.
    public var host: String
    public var presentation: Presentation
    /// The digest of the prototype's sources the frame was built from.
    public var revision: String
    public var semantics: [SemanticItem]
    /// What the frame does not show as the platform would.
    public var approximations: [String]

    /// What every capture of the macOS host leaves out, of the Mac it draws.
    public static let hostApproximations = [
        "the window's toolbar is macOS's: navigation bars and titles are drawn as a Mac draws them",
        "the window's title is resolved by AppKit in the host's language, not the variant's locale",
        "a focused field draws its caret but no focus ring",
    ]
}

/// An offscreen window that draws as the active one: it is never shown,
/// never takes the user's focus, and its controls look as in a focused app.
final class HostWindow: NSWindow {
    override var isKeyWindow: Bool { true }
    override var isMainWindow: Bool { true }
    override var canBecomeKey: Bool { true }
}
