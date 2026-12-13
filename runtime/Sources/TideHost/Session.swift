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

    init(id: String, prototype: String, scenario: String, variant: Variant, reply: ModuleReply) throws {
        self.id = id
        self.prototype = prototype
        self.scenario = scenario
        self.variant = variant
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

    func show(_ variant: Variant) {
        self.variant = variant
        window.appearance = NSAppearance(named: variant.dark ? .darkAqua : .aqua)
        window.setContentSize(NSSize(width: variant.width, height: variant.height))
    }

    /// Draws the run with `module`, until the frame is complete. A new
    /// library draws into a new view: `fresh` after a reload.
    func draw(_ module: LoadedModule, fresh: Bool = false) throws {
        let drawn = try module.render(RenderRequest(run: run, presentation: presentation, variant: variant), into: fresh ? nil : view)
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
    }

    /// The window as drawn, or the part of it `rect` (scene points) covers,
    /// as a PNG at 2x, in memory: a frame is written nowhere unless a
    /// capture asks (ADR 0004).
    func png(_ rect: Rect? = nil) throws -> (png: Data, width: Int, height: Int) {
        let frame = window.contentView?.superview ?? window.contentView!
        let whole = frame.bounds
        let bounds = rect.map { NSRect(x: Double($0.x), y: whole.height - Double($0.y + $0.height), width: Double($0.width), height: Double($0.height)) }
            .map { $0.intersection(whole) } ?? whole
        guard bounds.width >= 1, bounds.height >= 1, let bitmap = NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: Int(bounds.width * 2), pixelsHigh: Int(bounds.height * 2),
            bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
            colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0
        ) else { throw HostError.refused("no bitmap of \(bounds.size)") }
        bitmap.size = bounds.size
        frame.cacheDisplay(in: bounds, to: bitmap)
        guard let png = bitmap.representation(using: .png, properties: [:]) else {
            throw HostError.refused("the frame does not encode as PNG")
        }
        return (png, bitmap.pixelsWide, bitmap.pixelsHigh)
    }

    /// The window as drawn, written to `path` as a PNG at 2x.
    func capture(to path: URL, revision: String) throws -> Capture {
        let (png, width, height) = try png()
        try FileManager.default.createDirectory(at: path.deletingLastPathComponent(), withIntermediateDirectories: true)
        try png.write(to: path, options: .atomic)
        return Capture(
            path: path.path,
            sha256: SHA256.hash(data: png).map { String(format: "%02x", $0) }.joined(),
            width: width, height: height, scale: 2,
            session: id, scenario: scenario, screen: screen, variant: variant.id,
            presentation: presentation, revision: revision, semantics: semantics,
            approximations: variant.approximations + Capture.hostApproximations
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
    public var presentation: Presentation
    /// The digest of the prototype's sources the frame was built from.
    public var revision: String
    public var semantics: [SemanticItem]
    /// What the frame does not show as the platform would.
    public var approximations: [String]

    /// What every capture of the macOS host leaves out.
    public static let hostApproximations = [
        "the window's toolbar is macOS's: navigation bars and titles are drawn as a Mac draws them",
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
