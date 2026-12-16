import Foundation
import TideScene
import TideStarterApp

// The four functions the native host loads the Analytics module's flow by
// (TideScene.Module).

@_cdecl("tide_describe")
public func describe() -> UnsafeMutablePointer<CChar> { Module<AnalyticsFlow>.describe() }

@_cdecl("tide_call")
public func call(_ request: UnsafePointer<CChar>) -> UnsafeMutablePointer<CChar> { Module<AnalyticsFlow>.call(request) }

@_cdecl("tide_render")
public func render(_ view: UnsafeMutableRawPointer?, _ request: UnsafePointer<CChar>) -> UnsafeMutableRawPointer? {
    MainActor.assumeIsolated { Module<AnalyticsFlow>.render(view, request, stacked: true) }
}

@_cdecl("tide_free")
public func release(_ pointer: UnsafeMutablePointer<CChar>) { free(pointer) }
