#if os(macOS)
import AppKit
import SwiftUI
import TideScene

/// The locale, and the layout direction with it, a Mac `.sheet` is drawn in. SwiftUI hands the hosting view of
/// the window it makes for a sheet the presenting view's environment, but
/// its locale (and layout direction) the process's (macOS 27.2: under a
/// presenter in es_ES, a sheet read the host's en_JP): a host that draws a variant in a locale of its own gives that
/// hosting view the variant's, as on a Mac set to it, through the hosting
/// view's environment override, which SwiftUI exports but declares in no
/// interface. Only that view changes: the process's locale, and with it how
/// the window's catalog strings resolve, is never touched.
@MainActor
enum SheetLocale {
    /// Whether this macOS's SwiftUI has the override: without it a sheet is
    /// drawn in the host's locale.
    static var available: Bool { accessors != nil }

    /// Gives `view`, a sheet's hosting view, `variant`'s locale and its
    /// layout direction, answering whether that changed anything: SwiftUI
    /// draws it at the next turn of the run loop. Anything not a hosting
    /// view is left alone.
    static func give(_ view: NSView, _ variant: Variant) -> Bool {
        guard given.object(forKey: view) as String? != variant.locale, isHostingView(view),
              let (getter, setter) = accessors else { return false }
        let target = Unmanaged.passUnretained(view).toOpaque()
        var environment = unsafeBitCast((getter, target), to: Getter.self)() ?? EnvironmentValues()
        environment.locale = Locale(identifier: variant.locale)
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
