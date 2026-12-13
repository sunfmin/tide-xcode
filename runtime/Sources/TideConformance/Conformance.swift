import Foundation
import SwiftUI
import TideScene

/// The conformance scenario of the Moonlight profile, `moonlight.conformance`
/// (profile/moonlight.profile.json, `conformanceScenario`): the scene every
/// provider ships so one suite runs against any of them. The host links it
/// in beside the prototype it loads, so every endpoint it serves answers the
/// shared suite. Its controls, labels, traits and places are the profile's.
public enum Conformance: Prototype {
    public struct State: Codable, Equatable {
        public var name = ""
        public var secret = ""
        /// Who signed in, once submit was clicked.
        public var signedIn: String?
        /// The rows selected, by their stable identity.
        public var selected: [String] = []
        /// Most recent first: the order is not the rows' identity.
        public var rows = ["row:42", "row:7"]
    }

    public enum Action: Codable, Equatable {
        case name(String)
        case secret(String)
        case submit
        case toggle(String)
        case delete(Int)
    }

    public struct Fixtures: Codable, Equatable {}

    public static let name = "Moonlight conformance"

    public static let scenarios = [
        Scenario<Conformance>("moonlight.conformance", "Conformance", state: State(), fixtures: Fixtures()),
    ]

    /// The profile's two variants: English in light, Simplified Chinese in
    /// dark, both 390 by 844 points.
    public static let variants = [
        Variant("en", platform: "Mac", width: 390, height: 844, locale: "en"),
        Variant("zh-Hans", platform: "Mac", width: 390, height: 844, dark: true, locale: "zh-Hans"),
    ]

    public static func screen(of state: State) -> String { "conformance" }

    public static func semantics(of state: State) -> [SemanticItem] {
        Control.all(state).map { SemanticItem($0.id, role: $0.role, label: $0.label.en) }
    }

    public static func reduce(_ state: inout State, _ action: Action, _ world: inout World<Action, Fixtures>) {
        switch action {
        case .name(let text): state.name = text
        case .secret(let text): state.secret = text
        case .submit: state.signedIn = state.name
        case .toggle(let row):
            if state.selected.contains(row) { state.selected.removeAll { $0 == row } } else { state.selected.append(row) }
        case .delete: break
        }
    }

    @MainActor
    public static func view(_ state: State, send: @escaping (Action) -> Void) -> some View {
        ConformanceScreen(state: state, send: send)
    }

    /// One control of the scene: the profile's table, in its order.
    struct Control {
        var id: String
        var role: String
        var label: Label
        var rect: CGRect

        struct Label {
            var en: String
            var zh: String

            func callAsFunction(_ locale: Locale) -> String {
                locale.identifier.hasPrefix("zh") ? zh : en
            }
        }

        static let name = Control(id: "name", role: "textbox", label: Label(en: "Name", zh: "姓名"), rect: CGRect(x: 16, y: 100, width: 358, height: 44))
        static let secret = Control(id: "secret", role: "textbox", label: Label(en: "Password", zh: "密码"), rect: CGRect(x: 16, y: 160, width: 358, height: 44))
        static let submit = Control(id: "submit", role: "button", label: Label(en: "Sign in", zh: "登录"), rect: CGRect(x: 16, y: 220, width: 358, height: 44))
        static let status = Control(id: "status", role: "status", label: Label(en: "Status", zh: "状态"), rect: CGRect(x: 16, y: 280, width: 358, height: 24))
        static let archived = Control(id: "archived", role: "button", label: Label(en: "Archive", zh: "归档"), rect: CGRect(x: 16, y: 320, width: 358, height: 44))
        static let twins = [
            Control(id: "twin", role: "button", label: Label(en: "Delete", zh: "删除"), rect: CGRect(x: 16, y: 500, width: 170, height: 44)),
            Control(id: "twin", role: "button", label: Label(en: "Delete", zh: "删除"), rect: CGRect(x: 204, y: 500, width: 170, height: 44)),
        ]

        /// A row, placed by its position in the list.
        static func row(_ id: String, at position: Int) -> Control {
            let number = id.dropFirst("row:".count)
            return Control(id: id, role: "row", label: Label(en: "Invoice \(number)", zh: "发票 \(number)"),
                           rect: CGRect(x: 0, y: 380 + 56 * position, width: 390, height: 56))
        }

        /// The scroll container, and the messages it holds, placed at its
        /// offset 0.
        static let feed = Control(id: "feed", role: "list", label: Label(en: "Messages", zh: "消息"), rect: CGRect(x: 0, y: 560, width: 390, height: 168))
        static let messages = (1...5).map { n in
            Control(id: "message:\(n)", role: "row", label: Label(en: "Message \(n)", zh: "消息 \(n)"),
                    rect: CGRect(x: 0, y: 560 + 56 * (n - 1), width: 390, height: 56))
        }

        static func all(_ state: State) -> [Control] {
            [name, secret, submit, status, archived] + state.rows.enumerated().map { row($1, at: $0) } + twins + [feed] + messages
        }
    }
}

/// The scene: each control at the profile's place.
struct ConformanceScreen: View {
    typealias Control = Conformance.Control
    let state: Conformance.State
    let send: (Conformance.Action) -> Void
    @Environment(\.locale) private var locale

    var body: some View {
        ZStack(alignment: .topLeading) {
            Color.clear
            field(Control.name, text: state.name) { send(.name($0)) }
            field(Control.secret, text: state.secret, secure: true) { send(.secret($0)) }
            // Drawn by its own label, so the control is the profile's rect,
            // not the platform button's height.
            Button { send(.submit) } label: {
                Text(Control.submit.label(locale))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(RoundedRectangle(cornerRadius: 8).fill(Color.accentColor))
                    .contentShape(Rectangle())
            }
                .buttonStyle(.plain)
                .accessibilityAddTraits(state.signedIn != nil ? .isSelected : [])
                .place(Control.submit)
            Text(status)
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Control.status.label(locale))
                .accessibilityValue(status)
                .place(Control.status)
            Button(Control.archived.label(locale)) {}
                .disabled(true)
                .place(Control.archived)
            ForEach(Array(state.rows.enumerated()), id: \.element) { position, id in
                let row = Control.row(id, at: position)
                Button { send(.toggle(id)) } label: {
                    Text(row.label(locale))
                        .padding(.horizontal, 16)
                        .frame(width: row.rect.width, height: row.rect.height, alignment: .leading)
                        .contentShape(Rectangle())
                        // A selected row looks selected, so a frame shows
                        // which state it was drawn from.
                        .background(state.selected.contains(id) ? Color.accentColor.opacity(0.25) : Color.clear)
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(state.selected.contains(id) ? .isSelected : [])
                .place(row)
            }
            ForEach(Control.twins.indices, id: \.self) { index in
                Button(Control.twins[index].label(locale), role: .destructive) { send(.delete(index)) }
                    .place(Control.twins[index])
            }
            feed
        }
        // The profile places controls from the scene's top: the window's
        // title bar takes none of it.
        .ignoresSafeArea()
    }

    /// The messages in a scroll container of their own, placed by layout:
    /// a scroll view's frame is where it is laid out, not where it is drawn.
    private var feed: some View {
        let feed = Control.feed
        return ScrollView(.vertical) {
            VStack(spacing: 0) {
                ForEach(Control.messages, id: \.id) { message in
                    let selected = state.selected.contains(message.id)
                    Button { send(.toggle(message.id)) } label: {
                        Text(message.label(locale))
                            .padding(.horizontal, 16)
                            .frame(width: message.rect.width, height: message.rect.height, alignment: .leading)
                            .contentShape(Rectangle())
                            .background(selected ? Color.accentColor.opacity(0.25) : Color.clear)
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(selected ? .isSelected : [])
                    .frame(width: message.rect.width, height: message.rect.height)
                    .semantic(message.id)
                }
            }
        }
        .scrollIndicators(.never)
        .frame(width: feed.rect.width, height: feed.rect.height)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(feed.label(locale))
        .semantic(feed.id)
        .padding(.leading, feed.rect.minX)
        .padding(.top, feed.rect.minY)
    }

    private var status: String {
        guard let name = state.signedIn else { return "" }
        return locale.identifier.hasPrefix("zh") ? "已登录：\(name)" : "Signed in as \(name)"
    }

    @ViewBuilder
    private func field(_ control: Control, text: String, secure: Bool = false, edit: @escaping (String) -> Void) -> some View {
        let binding = Binding(get: { text }, set: edit)
        Group {
            if secure {
                SecureField(control.label(locale), text: binding)
            } else {
                TextField(control.label(locale), text: binding)
            }
        }
        .textFieldStyle(.roundedBorder)
        .accessibilityLabel(control.label(locale))
        .place(control)
    }
}

extension View {
    /// Draws this control at its place in the scene, named by its semantic
    /// ID.
    fileprivate func place(_ control: Conformance.Control) -> some View {
        frame(width: control.rect.width, height: control.rect.height)
            .semantic(control.id)
            .offset(x: control.rect.minX, y: control.rect.minY)
    }
}

/// The scene's four functions, as `TideScene.Module` exports them from a
/// prototype's library, linked into the host instead of loaded.
public enum ConformanceLibrary {
    public static let describe: @convention(c) () -> UnsafeMutablePointer<CChar> = { Module<Conformance>.describe() }
    public static let call: @convention(c) (UnsafePointer<CChar>) -> UnsafeMutablePointer<CChar> = { Module<Conformance>.call($0) }
    public static let render: @convention(c) (UnsafeMutableRawPointer?, UnsafePointer<CChar>) -> UnsafeMutableRawPointer? = { view, request in
        MainActor.assumeIsolated { Module<Conformance>.render(view, request) }
    }
    public static let free: @convention(c) (UnsafeMutablePointer<CChar>) -> Void = { Foundation.free($0) }
}
