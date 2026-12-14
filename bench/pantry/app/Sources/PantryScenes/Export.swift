import Foundation
import TideScene
import PantryApp

// The four functions the native host loads this library by (TideScene.Module).

@_cdecl("tide_describe")
public func describe() -> UnsafeMutablePointer<CChar> { Module<Pantry>.describe() }

@_cdecl("tide_call")
public func call(_ request: UnsafePointer<CChar>) -> UnsafeMutablePointer<CChar> { Module<Pantry>.call(request) }

@_cdecl("tide_render")
public func render(_ view: UnsafeMutableRawPointer?, _ request: UnsafePointer<CChar>) -> UnsafeMutableRawPointer? {
    MainActor.assumeIsolated { Module<Pantry>.render(view, request) }
}

@_cdecl("tide_free")
public func release(_ pointer: UnsafeMutablePointer<CChar>) { free(pointer) }
