import AppKit
import Foundation
import TideScene

/// A prototype's library, loaded: the four functions of `TideScene.Module`,
/// called with typed requests. Each load is of a private copy of the
/// library, so a rebuilt one loads beside the last; a Swift image is never
/// unloaded, so each reload keeps the previous one's code in memory until
/// the host exits.
@MainActor
public final class LoadedModule {
    public let catalog: Catalog
    private let call: @convention(c) (UnsafePointer<CChar>) -> UnsafeMutablePointer<CChar>
    private let draw: @convention(c) (UnsafeMutableRawPointer?, UnsafePointer<CChar>) -> UnsafeMutableRawPointer?
    private let release: @convention(c) (UnsafeMutablePointer<CChar>) -> Void

    /// The four functions of a library: loaded, or linked into the host.
    public struct Functions {
        public var describe: @convention(c) () -> UnsafeMutablePointer<CChar>
        public var call: @convention(c) (UnsafePointer<CChar>) -> UnsafeMutablePointer<CChar>
        public var render: @convention(c) (UnsafeMutableRawPointer?, UnsafePointer<CChar>) -> UnsafeMutableRawPointer?
        public var free: @convention(c) (UnsafeMutablePointer<CChar>) -> Void

        public init(
            describe: @escaping @convention(c) () -> UnsafeMutablePointer<CChar>,
            call: @escaping @convention(c) (UnsafePointer<CChar>) -> UnsafeMutablePointer<CChar>,
            render: @escaping @convention(c) (UnsafeMutableRawPointer?, UnsafePointer<CChar>) -> UnsafeMutableRawPointer?,
            free: @escaping @convention(c) (UnsafeMutablePointer<CChar>) -> Void
        ) {
            self.describe = describe
            self.call = call
            self.render = render
            self.free = free
        }
    }

    /// Loads the library at `path` through a copy at `copy`.
    public convenience init(_ path: URL, copy: URL) throws {
        try? FileManager.default.removeItem(at: copy)
        try FileManager.default.copyItem(at: path, to: copy)
        guard let handle = dlopen(copy.path, RTLD_NOW | RTLD_LOCAL) else {
            throw HostError.load("\(path.path) does not load: \(String(cString: dlerror()))")
        }
        func symbol<T>(_ name: String, as type: T.Type) throws -> T {
            guard let found = dlsym(handle, name) else {
                throw HostError.load("\(path.path) has no \(name): export TideScene.Module's four functions")
            }
            return unsafeBitCast(found, to: type)
        }
        try self.init(Functions(
            describe: try symbol(ModuleSymbol.describe, as: (@convention(c) () -> UnsafeMutablePointer<CChar>).self),
            call: try symbol(ModuleSymbol.call, as: (@convention(c) (UnsafePointer<CChar>) -> UnsafeMutablePointer<CChar>).self),
            render: try symbol(ModuleSymbol.render, as: (@convention(c) (UnsafeMutableRawPointer?, UnsafePointer<CChar>) -> UnsafeMutableRawPointer?).self),
            free: try symbol(ModuleSymbol.free, as: (@convention(c) (UnsafeMutablePointer<CChar>) -> Void).self)
        ), from: path.path)
    }

    /// The library whose functions are `functions`; `source` names it in
    /// errors.
    public init(_ functions: Functions, from source: String) throws {
        call = functions.call
        draw = functions.render
        release = functions.free
        let text = functions.describe()
        let json = String(cString: text)
        release(text)
        let found = try JSONDecoder().decode(Catalog.self, from: Data(json.utf8))
        guard found.abi == Catalog.abi else {
            throw HostError.load("\(source) speaks module ABI \(found.abi), this host \(Catalog.abi): rebuild it against this TideScene")
        }
        catalog = found
    }

    /// The prototype's answer to `request`.
    public func ask(_ request: ModuleRequest) throws -> ModuleReply {
        let json = String(decoding: try JSONEncoder().encode(request), as: UTF8.self)
        let answer = json.withCString { call($0) }
        defer { release(answer) }
        return try JSONDecoder().decode(ModuleReply.self, from: Data(String(cString: answer).utf8))
    }

    /// `request` drawn into `view` when it is one this library made, else
    /// into a new view.
    public func render(_ request: RenderRequest, into view: NSView?) throws -> NSView {
        let json = String(decoding: try JSONEncoder().encode(request), as: UTF8.self)
        let given = view.map { Unmanaged.passUnretained($0).toOpaque() }
        guard let drawn = json.withCString({ draw(given, $0) }) else {
            throw HostError.load("the library could not read the run it was asked to draw")
        }
        return Unmanaged<NSView>.fromOpaque(drawn).takeRetainedValue()
    }
}

/// Why the host could not do what it was asked.
public enum HostError: Error, CustomStringConvertible {
    case load(String)
    case build(String)
    case refused(String)

    public var description: String {
        switch self {
        case .load(let why), .build(let why), .refused(let why): return why
        }
    }
}
