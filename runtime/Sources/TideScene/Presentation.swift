import SwiftUI

/// What a session sets that belongs to no model: the focused field and the
/// item scrolled to. Each session keeps its own; production views follow it
/// through `semantic(_:)`, `focusable(_:)` and `scrolls(_:)`, and in an app
/// it is empty, so they behave as plain SwiftUI.
public struct Presentation: Codable, Equatable, Sendable {
    /// The semantic ID of the focused field.
    public var focus: String?
    /// The semantic ID of the item scrolled into view.
    public var scroll: String?

    public init(focus: String? = nil, scroll: String? = nil) {
        self.focus = focus
        self.scroll = scroll
    }
}

private struct PresentationKey: EnvironmentKey {
    static let defaultValue = Presentation()
}

extension EnvironmentValues {
    public var presentation: Presentation {
        get { self[PresentationKey.self] }
        set { self[PresentationKey.self] = newValue }
    }
}

extension View {
    /// Names this view by its semantic ID, for accessibility, scrolling and
    /// focus. Name a control, never a container: SwiftUI gives a
    /// container's identifier to every element inside it, over their own,
    /// and `evidence` names the ID they share in `shared`. A container that
    /// must be named keeps its children's IDs as an accessibility container:
    /// `.accessibilityElement(children: .contain).semantic(id)`.
    public func semantic(_ id: String) -> some View {
        self.id(id).accessibilityIdentifier(id)
    }

    /// Takes focus when the presentation focuses `id`.
    public func focusable(_ id: String) -> some View {
        modifier(FocusFollower(id: id))
    }

    /// Scrolls `proxy`'s content to the presentation's scroll target: its
    /// top to the content's, or by `anchor`, `.bottom` where a target may
    /// be taller than the screen and its end is what a capture must show.
    public func scrolls(_ proxy: ScrollViewProxy, anchor: UnitPoint = .top) -> some View {
        modifier(ScrollFollower(proxy: proxy, anchor: anchor))
    }
}

private struct FocusFollower: ViewModifier {
    let id: String
    @Environment(\.presentation) private var presentation
    @FocusState private var focused: Bool

    func body(content: Content) -> some View {
        content
            .focused($focused)
            .semantic(id)
            .onChange(of: presentation.focus, initial: true) { _, focus in focused = focus == id }
    }
}

private struct ScrollFollower: ViewModifier {
    let proxy: ScrollViewProxy
    let anchor: UnitPoint
    @Environment(\.presentation) private var presentation

    func body(content: Content) -> some View {
        content
            .onChange(of: presentation.scroll, initial: true) { _, target in scroll(to: target) }
    }

    private func scroll(to target: String?) {
        if let target { proxy.scrollTo(target, anchor: anchor) }
    }
}
