import Foundation
import SwiftUI

#if os(macOS)
import AppKit
#elseif canImport(UIKit)
import UIKit
#endif

/// The boundary between the host and a prototype built as a dynamic
/// library (docs/adr/0007-native-host.md): four C functions, JSON across
/// them, and what draws: an `NSView` on the macOS host, a
/// `UIViewController` on the iOS host. Nothing typed crosses it, so a host
/// keeps running while the library is rebuilt and loaded again.
///
/// A prototype's library exports them in four lines:
///
/// ```swift
/// @_cdecl("tide_describe") public func describe() -> UnsafeMutablePointer<CChar> { Module<App>.describe() }
/// @_cdecl("tide_call") public func call(_ r: UnsafePointer<CChar>) -> UnsafeMutablePointer<CChar> { Module<App>.call(r) }
/// @_cdecl("tide_render") public func render(_ v: UnsafeMutableRawPointer?, _ r: UnsafePointer<CChar>) -> UnsafeMutableRawPointer? { Module<App>.render(v, r) }
/// @_cdecl("tide_free") public func release(_ p: UnsafeMutablePointer<CChar>) { free(p) }
/// ```
public enum ModuleSymbol {
    public static let describe = "tide_describe"
    public static let call = "tide_call"
    public static let render = "tide_render"
    public static let free = "tide_free"
}

/// What the host asks of a prototype's run.
public struct ModuleRequest: Codable, Equatable {
    public enum Op: String, Codable {
        /// The run `scenario` starts.
        case start
        /// The run `scenario` ends on, its steps taken.
        case finish
        /// `run` with `action` sent.
        case send
        /// `run` with its clock moved on by `milliseconds`.
        case advance
        /// `run`, as the prototype now reads it: after a reload, the run a
        /// previous build left, or a refusal naming why it no longer reads.
        case adopt
        /// The actions the drawn views sent since last asked, oldest first,
        /// each encoded from its typed action: what a press or an edit on
        /// a production view asked for.
        case sent
    }

    public var op: Op
    public var scenario: String?
    public var run: JSONValue?
    public var action: JSONValue?
    public var milliseconds: Int?

    public init(_ op: Op, scenario: String? = nil, run: JSONValue? = nil, action: JSONValue? = nil, milliseconds: Int? = nil) {
        self.op = op
        self.scenario = scenario
        self.run = run
        self.action = action
        self.milliseconds = milliseconds
    }
}

/// What a prototype answers: the run and what it shows, or an error.
public struct ModuleReply: Codable, Equatable {
    public var run: JSONValue?
    public var screen: String?
    public var semantics: [SemanticItem]?
    /// `sent`'s answer.
    public var actions: [JSONValue]?
    public var error: String?

    public init(run: JSONValue? = nil, screen: String? = nil, semantics: [SemanticItem]? = nil, actions: [JSONValue]? = nil, error: String? = nil) {
        self.run = run
        self.screen = screen
        self.semantics = semantics
        self.actions = actions
        self.error = error
    }
}

/// What the host asks a prototype to draw.
public struct RenderRequest: Codable, Equatable {
    public var run: JSONValue
    public var presentation: Presentation
    public var variant: Variant

    public init(run: JSONValue, presentation: Presentation, variant: Variant) {
        self.run = run
        self.presentation = presentation
        self.variant = variant
    }
}

/// What the drawn views sent, until the host asks (`ModuleRequest.Op.sent`).
/// One list for the library: the host asks right after each input it
/// gives, on the main thread, so each action is of the session it touched.
nonisolated(unsafe) var sentActions: [JSONValue] = []

/// The library side of the boundary, for prototype `P`.
public enum Module<P: Prototype> {
    public static func describe() -> UnsafeMutablePointer<CChar> {
        encode(Catalog(P.self))
    }

    public static func call(_ request: UnsafePointer<CChar>) -> UnsafeMutablePointer<CChar> {
        encode(answer(String(cString: request)))
    }

    /// The reply to `request`, JSON in and out.
    public static func answer(_ request: String) -> ModuleReply {
        do {
            let request = try JSONDecoder().decode(ModuleRequest.self, from: Data(request.utf8))
            return try reply(to: request)
        } catch {
            return ModuleReply(error: "\(error)")
        }
    }

    static func reply(to request: ModuleRequest) throws -> ModuleReply {
        var run: Run<P>
        switch request.op {
        case .sent:
            defer { sentActions.removeAll() }
            return ModuleReply(actions: sentActions)
        case .start, .finish:
            guard let scenario = P.scenarios.first(where: { $0.id == request.scenario }) else {
                let known = P.scenarios.map(\.id).joined(separator: ", ")
                return ModuleReply(error: "no scenario \(request.scenario ?? "(none)") in \(P.name); scenarios are \(known)")
            }
            run = request.op == .start ? scenario.start : scenario.finish
        case .send, .advance, .adopt:
            guard let given = request.run else { return ModuleReply(error: "\(request.op) takes a run") }
            do {
                run = try given.decode(Run<P>.self)
            } catch {
                return ModuleReply(error: "the run does not read as \(P.name)'s state: \(describe(error))")
            }
            if request.op == .send {
                guard let action = request.action else { return ModuleReply(error: "send takes an action") }
                do {
                    run.send(try action.decode(P.Action.self))
                } catch {
                    return ModuleReply(error: "the action is not one of \(P.name)'s: \(describe(error))")
                }
            } else if request.op == .advance {
                run.advance(request.milliseconds ?? 0)
            }
        }
        return ModuleReply(
            run: try JSONValue(encoding: run),
            screen: P.screen(of: run.state),
            semantics: P.semantics(of: run.state)
        )
    }

    /// A decoding error in a line: what was missing or mistyped, and where.
    static func describe(_ error: Error) -> String {
        func path(_ context: DecodingError.Context) -> String {
            context.codingPath.map(\.stringValue).joined(separator: ".")
        }
        switch error as? DecodingError {
        case .keyNotFound(let key, let context)?:
            return "no \(key.stringValue) at \(path(context).isEmpty ? "the top" : path(context))"
        case .typeMismatch(_, let context)?, .valueNotFound(_, let context)?, .dataCorrupted(let context)?:
            return "\(context.debugDescription) at \(path(context))"
        default:
            return "\(error)"
        }
    }

    static func encode<T: Encodable>(_ value: T) -> UnsafeMutablePointer<CChar> {
        let data = (try? JSONEncoder().encode(value)) ?? Data("{\"error\":\"unencodable\"}".utf8)
        return strdup(String(decoding: data, as: UTF8.self))!
    }

    #if os(macOS)
    /// Draws `request`'s run into `view`, when it is one this function made,
    /// or into a new view; either way answers it retained, for the caller to
    /// release. Nil when the request does not read.
    @MainActor
    public static func render(_ view: UnsafeMutableRawPointer?, _ request: UnsafePointer<CChar>) -> UnsafeMutableRawPointer? {
        guard let request = try? JSONDecoder().decode(RenderRequest.self, from: Data(String(cString: request).utf8)),
              let run = try? request.run.decode(Run<P>.self)
        else { return nil }
        let root = self.view(of: run, request)
        let size = NSRect(x: 0, y: 0, width: request.variant.width, height: request.variant.height)
        if let view, let hosting = Unmanaged<NSView>.fromOpaque(view).takeUnretainedValue() as? NSHostingView<AnyView> {
            // In a window, the window sizes it.
            hosting.rootView = root
            if hosting.window == nil { hosting.frame = size }
            return Unmanaged.passRetained(hosting as NSView).toOpaque()
        }
        let hosting = NSHostingView(rootView: root)
        hosting.frame = size
        return Unmanaged.passRetained(hosting as NSView).toOpaque()
    }
    #elseif canImport(UIKit)
    /// Draws `request`'s run into the controller `view`, when it is one
    /// this function made, or into a new one; either way answers it
    /// retained, for the caller to release. Nil when the request does not
    /// read. The host sizes and places the controller's view.
    @MainActor
    public static func render(_ view: UnsafeMutableRawPointer?, _ request: UnsafePointer<CChar>) -> UnsafeMutableRawPointer? {
        guard let request = try? JSONDecoder().decode(RenderRequest.self, from: Data(String(cString: request).utf8)),
              let run = try? request.run.decode(Run<P>.self)
        else { return nil }
        let root = self.view(of: run, request)
        if let view, let hosting = Unmanaged<UIViewController>.fromOpaque(view).takeUnretainedValue() as? UIHostingController<AnyView> {
            hosting.rootView = root
            return Unmanaged.passRetained(hosting as UIViewController).toOpaque()
        }
        let hosting = UIHostingController(rootView: root)
        return Unmanaged.passRetained(hosting as UIViewController).toOpaque()
    }
    #endif

    /// The production view of `request`'s run, in its presentation and
    /// variant, its actions kept for `sent`.
    @MainActor
    static func view(of run: Run<P>, _ request: RenderRequest) -> AnyView {
        AnyView(
            P.view(run.state) { action in
                if let sent = try? JSONValue(encoding: action) { sentActions.append(sent) }
            }
                .environment(\.presentation, request.presentation)
                .variant(request.variant)
        )
    }
}
