#if os(macOS)
import AppKit
import SwiftUI

/// What a window's content asks of its title bar with `toolbarBackground`
/// for `.windowToolbar`. SwiftUI gives it to the windows it makes for an app
/// and to no other: a host window's bar stayed the system's, near white over
/// an app's own ground beside an inspector (macOS 27.3). It keeps what was
/// asked in the hosting view, in no public property, read here by
/// reflection.
@MainActor
final class WindowToolbar {
    /// What a capture leaves out where this macOS's SwiftUI keeps what was
    /// asked elsewhere, as the last window drawn found it.
    private(set) static var approximations: [String] = []

    /// Whether the bar is clear because the content asked: a bar the
    /// content cleared itself, on the window, is left as it is.
    private var cleared = false
    /// Whether the last window drawn told what its content asks of the bar.
    private(set) var told = false
    /// The color asked for, drawn across the bar under its items.
    private var ground: NSHostingView<AnyView>?

    /// Gives `window`'s title bar what its content asks, as an app's window
    /// takes it: clear where its background is hidden or a color, and that
    /// color unless hidden. Answers whether the bar turned clear or back,
    /// which AppKit lays out at the next turn.
    func give(_ window: NSWindow) -> Bool {
        let asked = window.contentView.flatMap(Self.asked)
        told = asked != nil
        Self.approximations = asked == nil ? ["the window's title bar is the system's, whatever `toolbarBackground` asks for `.windowToolbar`: this macOS's SwiftUI does not tell the host"] : []
        let color = asked?.hidden == true ? nil : asked?.color
        draw(color, in: window)
        let clear = asked?.hidden == true || color != nil
        guard clear != cleared else { return false }
        cleared = clear
        window.titlebarAppearsTransparent = clear
        return true
    }

    private func draw(_ color: AnyShapeStyle?, in window: NSWindow) {
        guard let color, let bar = window.contentView?.superview.flatMap(ScrollPocket.bars)?.first else {
            ground?.removeFromSuperview()
            ground = nil
            return
        }
        let filled = AnyView(Rectangle().fill(color).ignoresSafeArea().accessibilityHidden(true))
        let drawn = ground ?? NSHostingView(rootView: filled)
        drawn.rootView = filled
        if drawn.superview !== bar {
            drawn.frame = bar.bounds
            drawn.autoresizingMask = [.width, .height]
            bar.addSubview(drawn, positioned: .below, relativeTo: nil)
        }
        ground = drawn
        drawn.layoutSubtreeIfNeeded()
    }

    /// What `view`, a window's hosting view, was asked for the bar; nil
    /// where it does not tell.
    private static func asked(of view: NSView) -> (hidden: Bool, color: AnyShapeStyle?)? {
        let bars = ["delegate", "barAppearanceBridge", "barConfigurations"].reduce(view as Any?) { stored($1, of: $0) }
        let bar = bars.flatMap { bars in
            Mirror(reflecting: bars).children.lazy.map { Array(Mirror(reflecting: $0.value).children) }
                .first { $0.count == 2 && String(describing: $0[0].value) == "windowToolbar" }?[1].value
        }
        guard let role = stored("role", of: stored("backgroundVisibility", of: bar)) else { return nil }
        return (String(describing: role) == "hidden", stored("background", of: bar) as? AnyShapeStyle)
    }

    /// The property `name` of `value`, a superclass's among them, out of its
    /// optional.
    private static func stored(_ name: String, of value: Any?) -> Any? {
        guard let value else { return nil }
        let found = sequence(first: Mirror(reflecting: value), next: \.superclassMirror)
            .lazy.compactMap { $0.children.first { $0.label == name }?.value }.first
        guard let found else { return nil }
        let mirror = Mirror(reflecting: found)
        return mirror.displayStyle == .optional ? mirror.children.first?.value : found
    }
}
#endif
