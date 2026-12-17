import Foundation
import TideScene
#if os(macOS)
import AppKit

/// What a library draws into: a view on the macOS host.
public typealias SceneView = NSView
#else
import UIKit

/// What a library draws into: a view controller on the iOS host, which
/// places its view in the session's window.
public typealias SceneView = UIViewController
#endif

/// A prototype's library, loaded: the four functions of `TideScene.Module`,
/// called with typed requests. Each load is of a private copy of the
/// library, so a rebuilt one loads beside the last; a Swift image is never
/// unloaded, so each reload keeps the previous one's code in memory until
/// the host exits.
@MainActor
public final class LoadedModule {
    public let catalog: Catalog

    /// The item `scenario`'s finished frame is scrolled to, if it names one.
    func scroll(of scenario: String) -> String? { catalog.scenarios.first { $0.id == scenario }?.scroll }

    private let call: @convention(c) (UnsafePointer<CChar>) -> UnsafeMutablePointer<CChar>
    private let draw: @convention(c) (UnsafeMutableRawPointer?, UnsafePointer<CChar>) -> UnsafeMutableRawPointer?
    private let release: @convention(c) (UnsafeMutablePointer<CChar>) -> Void

    /// Loads the library at `path` through a copy at `copy`, or where it is
    /// when `copy` is nil (the iOS host's, signed inside its app). Its
    /// resource bundles stay where it was built: SwiftPM's `Bundle.module`
    /// finds them there by `PACKAGE_RESOURCE_BUNDLE_PATH`, as neither the
    /// copy's directory nor the host's holds them.
    public convenience init(_ path: URL, copy: URL?) throws {
        var loaded = path
        if let copy {
            try? FileManager.default.removeItem(at: copy)
            try FileManager.default.copyItem(at: path, to: copy)
            loaded = copy
        }
        // SwiftPM's `Bundle.module` looks for a target's resources beside
        // the image, which is the copy; this names where they were built.
        setenv("PACKAGE_RESOURCE_BUNDLE_PATH", path.deletingLastPathComponent().path, 1)
        guard let handle = dlopen(loaded.path, RTLD_NOW | RTLD_LOCAL) else {
            throw HostError.load("\(path.path) does not load: \(String(cString: dlerror()))")
        }
        func symbol<T>(_ name: String, as type: T.Type) throws -> T {
            guard let found = dlsym(handle, name) else {
                throw HostError.load("\(path.path) has no \(name): export TideScene.Module's four functions")
            }
            return unsafeBitCast(found, to: type)
        }
        try self.init(
            describe: try symbol(ModuleSymbol.describe, as: (@convention(c) () -> UnsafeMutablePointer<CChar>).self),
            call: try symbol(ModuleSymbol.call, as: (@convention(c) (UnsafePointer<CChar>) -> UnsafeMutablePointer<CChar>).self),
            render: try symbol(ModuleSymbol.render, as: (@convention(c) (UnsafeMutableRawPointer?, UnsafePointer<CChar>) -> UnsafeMutableRawPointer?).self),
            free: try symbol(ModuleSymbol.free, as: (@convention(c) (UnsafeMutablePointer<CChar>) -> Void).self),
            from: path.path
        )
    }

    /// The library of these four functions, loaded or linked into the host;
    /// `source` names it in errors.
    public init(
        describe: @convention(c) () -> UnsafeMutablePointer<CChar>,
        call: @escaping @convention(c) (UnsafePointer<CChar>) -> UnsafeMutablePointer<CChar>,
        render: @escaping @convention(c) (UnsafeMutableRawPointer?, UnsafePointer<CChar>) -> UnsafeMutableRawPointer?,
        free: @escaping @convention(c) (UnsafeMutablePointer<CChar>) -> Void,
        from source: String
    ) throws {
        self.call = call
        draw = render
        release = free
        let text = describe()
        let json = String(cString: text)
        release(text)
        // The ABI first: a catalog of another reads otherwise, if at all.
        struct Spoken: Decodable { var abi: Int }
        let abi = try JSONDecoder().decode(Spoken.self, from: Data(json.utf8)).abi
        guard Catalog.readable.contains(abi) else {
            throw ModuleFault(library: abi, host: Catalog.readable)
        }
        let found = try JSONDecoder().decode(Catalog.self, from: Data(json.utf8))
        catalog = found
    }

    /// The prototype's answer to `request`.
    public func ask(_ request: ModuleRequest) throws -> ModuleReply {
        let json = String(decoding: try JSONEncoder().encode(request), as: UTF8.self)
        let answer = json.withCString { call($0) }
        defer { release(answer) }
        return try JSONDecoder().decode(ModuleReply.self, from: Data(String(cString: answer).utf8))
    }

    /// Why `render` drew nothing: the library's own `TideScene` read no run
    /// of the request, as one older than the host's refuses a device it
    /// does not know (`Captures.write` leaves such a variant out).
    static let unreadable = "the library could not read the run it was asked to draw"

    /// `request` drawn into `view` when it is one this library made, else
    /// into a new view.
    public func render(_ request: RenderRequest, into view: SceneView?) throws -> SceneView {
        let json = String(decoding: try JSONEncoder().encode(request), as: UTF8.self)
        let given = view.map { Unmanaged.passUnretained($0).toOpaque() }
        guard let drawn = json.withCString({ draw(given, $0) }) else {
            throw HostError.load(LoadedModule.unreadable)
        }
        return Unmanaged<SceneView>.fromOpaque(drawn).takeRetainedValue()
    }
}
