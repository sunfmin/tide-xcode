import AppKit
import Foundation
import TideScene

/// One control of a session's frame, as its production views draw it: read
/// from the accessibility elements SwiftUI makes for the session's own
/// window, never from the desktop. A control is any element carrying a
/// semantic ID (`View.semantic(_:)`).
public struct Control: Codable, Equatable {
    /// Its semantic ID: what a test, a replay or a reviewer names.
    public var id: String
    /// What the prototype declares it is (`SemanticItem.role`), or else what
    /// its element is: `button`, `textbox`, `text`, `row`.
    public var role: String
    /// What it reads as, in the session's variant: translated.
    public var label: String
    /// What a field holds, or a labelled element shows. Never a secure
    /// field's.
    public var value: String?
    /// Of `button`, `textField`, `secure`, `disabled`, `selected`, `focused`,
    /// `row`, `offscreen`.
    public var traits: [String]
    /// Where it is in the scene, in points from its top left. A control
    /// scrolled out of view, or not yet drawn, is `offscreen` and has none.
    public var rect: Rect
}

/// A rectangle in scene points.
public struct Rect: Codable, Equatable {
    public var x: Int
    public var y: Int
    public var width: Int
    public var height: Int

    public static let none = Rect(x: 0, y: 0, width: 0, height: 0)
}

/// Why an input was refused, for a client to map onto its own errors.
public enum InputRefusal: String, Codable {
    /// No control carries the semantic ID (or not that many do).
    case missingTarget = "missing-target"
    /// The control is disabled, or does not take that input.
    case notInteractable = "not-interactable"
}

/// An input refused, with what the client is told.
struct InputError: Error, CustomStringConvertible {
    var refusal: InputRefusal
    var description: String
}

/// The accessibility elements of a window: SwiftUI's own (the
/// `NSAccessibility` protocol, read by selector) and AppKit's (the attribute
/// API), in one reading. In-process only: the cross-process API, which
/// reaches other apps, is never used.
@MainActor
enum Accessibility {
    /// Asks AppKit to build the accessibility elements of every window the
    /// host draws: SwiftUI makes them only when something reads them, and an
    /// offscreen window is never read by the system.
    static func enable() {
        NSApp.accessibilitySetValue(true, forAttribute: NSAccessibility.Attribute(rawValue: "AXEnhancedUserInterface"))
    }

    static func attribute(_ element: NSObject, _ name: String) -> Any? {
        let selector = NSSelectorFromString("accessibility" + name)
        if element.responds(to: selector), let value = element.value(forKey: "accessibility" + name) { return value }
        return element.accessibilityAttributeValue(NSAccessibility.Attribute(rawValue: "AX" + name))
    }

    static func string(_ element: NSObject, _ name: String) -> String? {
        (attribute(element, name) as? String).flatMap { $0.isEmpty ? nil : $0 }
    }

    static func flag(_ element: NSObject, _ name: String) -> Bool? {
        let selector = NSSelectorFromString("isAccessibility" + name)
        if element.responds(to: selector) { return element.value(forKey: "accessibility" + name) as? Bool }
        return (element.accessibilityAttributeValue(NSAccessibility.Attribute(rawValue: "AX" + name)) as? NSNumber)?.boolValue
    }

    static func children(_ element: NSObject) -> [NSObject] {
        (attribute(element, "Children") as? [Any])?.compactMap { $0 as? NSObject } ?? []
    }

    /// Every element under `root` that carries an identifier, in reading
    /// order, with the element's screen frame.
    static func identified(under root: NSObject) -> [(id: String, element: NSObject)] {
        var found: [(String, NSObject)] = []
        func walk(_ element: NSObject) {
            if let id = string(element, "Identifier") { found.append((id, element)) }
            for child in children(element) { walk(child) }
        }
        walk(root)
        return found
    }

    static func frame(_ element: NSObject) -> NSRect? {
        if let frame = attribute(element, "Frame") as? NSRect { return frame }
        guard let position = (attribute(element, "Position") as? NSValue)?.pointValue,
              let size = (attribute(element, "Size") as? NSValue)?.sizeValue else { return nil }
        return NSRect(origin: position, size: size)
    }

    /// Presses `element` as an assistive client would: the view's own
    /// action runs.
    static func press(_ element: NSObject) {
        let selector = NSSelectorFromString("accessibilityPerformPress")
        if element.responds(to: selector) {
            _ = element.perform(selector)
        } else {
            element.accessibilityPerformAction(.press)
        }
    }
}

extension Session {
    /// The controls the session's window shows, in reading order, then those
    /// the prototype declares that no element draws (scrolled away, or drawn
    /// by the platform, such as a navigation title): the latter `offscreen`.
    /// An identifier the prototype does not declare (AppKit names some of
    /// its own) is no control.
    func controls() -> [Control] {
        let drawn = located()
        return drawn.map(\.control) + offscreen(drawn.map(\.control.id))
    }

    /// Each drawn control with the element it was read from.
    func located() -> [(control: Control, element: NSObject)] {
        guard let root = window.contentView else { return [] }
        let declared = Dictionary(semantics.map { ($0.id, $0.role) }, uniquingKeysWith: { first, _ in first })
        let scene = window.frame
        return Accessibility.identified(under: root).filter { declared[$0.id] != nil }.map { id, element in
            let role = Accessibility.string(element, "Role") ?? ""
            let secure = Accessibility.string(element, "Subrole") == "AXSecureTextField"
            let field = role == "AXTextField" || role == "AXTextArea"
            let explicit = Accessibility.string(element, "Label") ?? Accessibility.string(element, "Title")
            // SwiftUI answers `accessibilityValue(_:)` as the value's
            // description; a field's text is its value.
            let shown = Accessibility.attribute(element, "Value").flatMap { $0 as? String } ?? Accessibility.string(element, "ValueDescription")
            var traits: [String] = []
            if role == "AXButton" { traits.append("button") }
            if field { traits.append("textField") }
            if secure { traits.append("secure") }
            if Accessibility.flag(element, "Enabled") == false { traits.append("disabled") }
            if Accessibility.flag(element, "Selected") == true { traits.append("selected") }
            if declared[id] == "row" { traits.append("row") }
            if presentation.focus == id { traits.append("focused") }
            let rect = Accessibility.frame(element).map { frame in
                Rect(x: Int((frame.minX - scene.minX).rounded()), y: Int((scene.maxY - frame.maxY).rounded()),
                     width: Int(frame.width.rounded()), height: Int(frame.height.rounded()))
            } ?? .none
            // Laid out, but where the scene does not show it.
            if Accessibility.frame(element).map({ !$0.intersects(scene) }) ?? true { traits.append("offscreen") }
            let control = Control(
                id: id, role: declared[id] ?? Session.role(of: role), label: explicit ?? (field ? "" : shown ?? ""),
                value: secure ? nil : (field || explicit != nil ? shown : nil), traits: traits, rect: rect
            )
            return (control, element)
        }
    }

    /// The declared items no element of the window carries.
    private func offscreen(_ ids: [String]) -> [Control] {
        let drawn = Set(ids)
        return semantics.filter { !drawn.contains($0.id) }.map { item in
            Control(id: item.id, role: item.role, label: item.label, value: nil,
                    traits: (item.role == "row" ? ["row"] : []) + ["offscreen"], rect: .none)
        }
    }

    private static func role(of element: String) -> String {
        switch element {
        case "AXButton": return "button"
        case "AXTextField", "AXTextArea": return "textbox"
        case "AXRow", "AXCell": return "row"
        default: return "text"
        }
    }

    /// The `index`th drawn control carrying `id`, scrolled into view first
    /// when the prototype declares it but it is not drawn.
    func element(_ id: String, index: Int, module: LoadedModule) throws -> (control: Control, element: NSObject) {
        func find() -> (control: Control, element: NSObject)? {
            let matching = located().filter { $0.control.id == id }
            return index < matching.count ? matching[index] : nil
        }
        if let found = find(), !found.control.traits.contains("offscreen") { return found }
        if semantics.contains(where: { $0.id == id }) {
            present(Presentation(focus: presentation.focus, scroll: id))
            try draw(module)
            if let found = find() { return found }
        }
        throw InputError(refusal: .missingTarget, description: "no control \(id)\(index > 0 ? " #\(index + 1)" : "") in session \(self.id)")
    }
}

/// The keys of WebDriver's key table that edit a field; any other
/// character is typed as it is.
enum EditKey {
    static let enter: Character = "\u{E007}"
    static let returnKey: Character = "\u{E006}"
    static let backspace: Character = "\u{E003}"
}

extension Session {
    /// Presses the control as the user would: a field takes focus; any
    /// other control's view runs its own action, and each action it sends
    /// is applied to the run. Answers the actions applied.
    func press(_ id: String, index: Int, module: LoadedModule) throws -> [JSONValue] {
        let (control, element) = try element(id, index: index, module: module)
        guard !control.traits.contains("disabled") else {
            throw InputError(refusal: .notInteractable, description: "\(id) is disabled")
        }
        if control.traits.contains("textField") {
            present(Presentation(focus: id, scroll: presentation.scroll))
            try draw(module)
            return []
        }
        _ = try module.ask(ModuleRequest(.sent))
        Accessibility.press(element)
        return try applySent(module)
    }

    /// Types `text` into the field, after what it holds or in its place
    /// (`replace`), through the window's own field editor: the view's
    /// binding sends each edit as it would for the user. The field takes
    /// focus. Answers the actions applied.
    func type(_ id: String, index: Int, text: String, replace: Bool, module: LoadedModule) throws -> [JSONValue] {
        let (control, element) = try element(id, index: index, module: module)
        guard control.traits.contains("textField"), !control.traits.contains("disabled") else {
            throw InputError(refusal: .notInteractable, description: "\(id) takes no text")
        }
        guard let field = textField(at: Accessibility.frame(element)), window.makeFirstResponder(field),
              let editor = window.fieldEditor(false, for: field) as? NSTextView
        else { throw InputError(refusal: .notInteractable, description: "\(id) has no editable field") }
        _ = try module.ask(ModuleRequest(.sent))
        present(Presentation(focus: id, scroll: presentation.scroll))
        var applied: [JSONValue] = []
        // Each edit is taken and drawn before the next: a view drawn from
        // the run's old text would write it back into the field.
        func edit(_ change: () -> Void) throws {
            change()
            applied += try applySent(module)
        }
        let length = (editor.string as NSString).length
        editor.setSelectedRange(replace ? NSRange(location: 0, length: length) : NSRange(location: length, length: 0))
        if replace { try edit { editor.insertText("", replacementRange: editor.selectedRange()) } }
        for character in text {
            switch character {
            case EditKey.enter, EditKey.returnKey: try edit { editor.insertNewline(nil) }
            case EditKey.backspace: try edit { editor.deleteBackward(nil) }
            default: try edit { editor.insertText(String(character), replacementRange: editor.selectedRange()) }
            }
        }
        return applied
    }

    /// Scrolls the scroll view under the scene point `x, y` by `dx, dy`
    /// points, as a wheel would, without an event.
    func wheel(x: Double, y: Double, dx: Double, dy: Double, module: LoadedModule) throws {
        guard let root = window.contentView else { return }
        let point = NSPoint(x: x, y: root.bounds.height - y)
        guard let scroll = root.hitTest(point)?.enclosingScrollView else {
            throw InputError(refusal: .missingTarget, description: "nothing scrolls at \(Int(x)),\(Int(y))")
        }
        let clip = scroll.contentView
        clip.scroll(to: NSPoint(x: clip.bounds.origin.x + dx, y: clip.bounds.origin.y + (clip.isFlipped ? dy : -dy)))
        scroll.reflectScrolledClipView(clip)
        try draw(module)
    }

    /// Applies each action the views sent, in order, then draws.
    private func applySent(_ module: LoadedModule) throws -> [JSONValue] {
        let actions = try module.ask(ModuleRequest(.sent)).actions ?? []
        for action in actions {
            try take(try module.ask(ModuleRequest(.send, run: run, action: action)))
        }
        try draw(module)
        return actions
    }

    /// The editable AppKit field drawn where `frame` (screen points) is.
    private func textField(at frame: NSRect?) -> NSTextField? {
        guard let frame, let root = window.contentView else { return nil }
        func fields(_ view: NSView) -> [NSTextField] {
            ((view as? NSTextField).map { [$0] } ?? []) + view.subviews.flatMap(fields)
        }
        return fields(root).filter(\.isEditable).first { field in
            let shown = window.convertToScreen(field.convert(field.bounds, to: nil))
            return frame.contains(NSPoint(x: shown.midX, y: shown.midY)) || shown.contains(NSPoint(x: frame.midX, y: frame.midY))
        }
    }
}
