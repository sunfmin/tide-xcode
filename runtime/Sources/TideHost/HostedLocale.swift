#if os(macOS)
import AppKit
import SwiftUI
import TideScene

/// The locale, its calendar and its layout direction, that a Mac window's title
/// and a `.sheet` are drawn in. SwiftUI takes them from a hosting view's own
/// environment, where the variant's, set on the view it hosts, does not
/// reach: the process's locale stands there (macOS 27.2: under a presenter
/// in es_ES, a sheet read the host's en_JP, and an es_ES window's title was
/// its catalog's English). A host that draws a variant in a locale of its
/// own gives the hosting view the variant's, as on a Mac set to it, through
/// its environment override, which SwiftUI exports but declares in no
/// interface. Only that view changes: the process's locale is never touched.
@MainActor
enum HostedLocale {
    /// Whether this macOS's SwiftUI has the override: without it a sheet and
    /// a window's title are in the host's locale.
    static var available: Bool { accessors != nil }

    /// Gives `view`, a window's or a sheet's hosting view, `variant`'s locale, its
    /// calendar and its layout direction, answering whether that changed anything: SwiftUI
    /// draws it at the next turn of the run loop. Anything not a hosting
    /// view is left alone.
    static func give(_ view: NSView, _ variant: Variant) -> Bool {
        guard given.object(forKey: view) as String? != variant.locale, isHostingView(view),
              let (getter, setter) = accessors else { return false }
        let target = Unmanaged.passUnretained(view).toOpaque()
        var environment = unsafeBitCast((getter, target), to: Getter.self)() ?? EnvironmentValues()
        environment.locale = Locale(identifier: variant.locale)
        environment.calendar = variant.calendar
        environment.layoutDirection = variant.layoutDirection
        unsafeBitCast((setter, target), to: Setter.self)(environment)
        given.setObject(variant.locale as NSString, forKey: view)
        return true
    }

    /// The locale given each hosting view, so a view is given it once.
    private static let given = NSMapTable<NSView, NSString>.weakToStrongObjects()

    /// Whether `view` is an `NSHostingView` of any content: the override's
    /// accessors are its class's.
    private static func isHostingView(_ view: NSView) -> Bool {
        sequence(first: object_getClass(view), next: { $0.flatMap(class_getSuperclass) }).prefix { $0 != nil }
            .contains { NSStringFromClass($0!).hasPrefix("_TtGC7SwiftUI13NSHostingView") }
    }

    // `NSHostingView.environmentOverride`'s dispatch thunks. A method's
    // `self` travels where a closure's context does, so each is called as a
    // closure whose context is the view; the setter takes its value owned.
    private typealias Getter = () -> EnvironmentValues?
    private typealias Setter = (consuming EnvironmentValues?) -> Void
    // Both or neither: one without the other is no override.
    private static let accessors: (getter: UnsafeMutableRawPointer, setter: UnsafeMutableRawPointer)? = {
        let swiftUI = UnsafeMutableRawPointer(bitPattern: -2)
        guard let getter = dlsym(swiftUI, "$s7SwiftUI13NSHostingViewC19environmentOverrideAA17EnvironmentValuesVSgvgTj"),
              let setter = dlsym(swiftUI, "$s7SwiftUI13NSHostingViewC19environmentOverrideAA17EnvironmentValuesVSgvsTj") else { return nil }
        return (getter, setter)
    }()
}
#endif
