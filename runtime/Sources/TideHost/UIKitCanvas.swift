#if os(iOS)
import SwiftUI
import TideScene
import UIKit

/// What draws a session in the iOS host's app: a UIKit window of its own in
/// the app's window scene, the production view in a `UIHostingController`
/// under a container that sets the variant's traits. Its accessibility
/// elements are read in process; its fields are edited through UIKit's own
/// text input. Nothing here imitates iOS: it is iOS's runtime, on the Mac
/// (docs/adr/0015-platform-host.md).
@MainActor
final class Canvas {
    /// The scene every session's window is placed in: the app's, set as it
    /// connects (the `tide-ios-host` app's scene delegate), accessibility
    /// turned on as it is.
    static var scene: UIWindowScene? {
        didSet {
            enableAccessibility()
            // A frame is of the state reached, never of a transition: a
            // navigation push lands at once.
            UIView.setAnimationsEnabled(false)
        }
    }

    /// Turns on the app's accessibility, as an assistive client running
    /// would: SwiftUI makes a view's accessibility elements only then, and
    /// nothing outside the app reads them. In process only.
    private static func enableAccessibility() {
        let library = dlopen("/usr/lib/libAccessibility.dylib", RTLD_NOW) ?? UnsafeMutableRawPointer(bitPattern: -2)
        guard let found = dlsym(library, "_AXSApplicationAccessibilitySetEnabled") else { return }
        unsafeBitCast(found, to: (@convention(c) (Int32) -> Void).self)(1)
    }

    let window: UIWindow
    private let container = UIViewController()
    private var controller: UIViewController?

    /// `whole` is the macOS host's: an iOS window has no bars of its own.
    init(_ variant: Variant, whole: Bool) {
        window = Canvas.scene.map { UIWindow(windowScene: $0) } ?? UIWindow(frame: .zero)
        window.rootViewController = container
        show(variant)
        window.isHidden = false
    }

    /// What a capture of `variant` in the iOS host's app does not show as
    /// the device would.
    static func approximations(of variant: Variant) -> [String] {
        let device = UIDevice.current.userInterfaceIdiom == .phone ? "iPhone" : "iPad"
        var found = [
            "iOS's UIKit and SwiftUI on a Mac with Apple silicon (an iOS app on the Mac, \(device) idiom), not on \(variant.platform) hardware",
            "the window is the variant's size in points; the scene's own screen is the Mac's, at scale \(Int(Canvas.scene?.screen.scale ?? 0))",
            "no safe areas, status bar, home indicator or Dynamic Island: the window's safe area is the Mac's",
            "no software keyboard: text is typed through UIKit's text input",
            "no touch, haptics or device sensors",
        ]
        if variant.dynamicTypeSize != .large, !Canvas.textScales {
            found.append("text size \(variant.textSize) asked, but this runtime draws every text size as Large (measured at launch): text growth and wrapping at \(variant.textSize) stay pending on a device")
        }
        if variant.platform == "iPhone", UIDevice.current.userInterfaceIdiom != .phone {
            found.append("the iPhone idiom and compact width are trait overrides on the session's window; the process's device idiom is iPad")
        }
        return found
    }

    /// Whether this runtime draws text larger at a larger text size: an
    /// iOS app on the Mac draws every size as Large. Measured, never
    /// assumed: the body style's size at Large and at xxxLarge.
    static let textScales: Bool = {
        func body(_ size: UIContentSizeCategory) -> CGFloat {
            UIFontMetrics(forTextStyle: .body).scaledValue(for: 17, compatibleWith: UITraitCollection(preferredContentSizeCategory: size))
        }
        return body(.extraExtraExtraLarge) > body(.large)
    }()

    /// Sizes the window as `variant` and sets the traits it stands for:
    /// size classes, idiom, appearance and text size.
    func show(_ variant: Variant) {
        window.frame = CGRect(x: 0, y: 0, width: variant.width, height: variant.height)
        let phone = variant.platform == "iPhone"
        container.traitOverrides.horizontalSizeClass = phone ? .compact : .regular
        container.traitOverrides.verticalSizeClass = .regular
        container.traitOverrides.userInterfaceIdiom = phone ? .phone : (variant.platform == "Mac" ? .mac : .pad)
        container.traitOverrides.userInterfaceStyle = variant.dark ? .dark : .light
        container.traitOverrides.preferredContentSizeCategory = UIContentSizeCategory(variant.dynamicTypeSize)
        window.overrideUserInterfaceStyle = variant.dark ? .dark : .light
    }

    /// Draws `request` until the frame is laid out.
    func draw(_ module: LoadedModule, _ request: RenderRequest, fresh: Bool, of scenario: String) throws {
        if window.frame.size != CGSize(width: request.variant.width, height: request.variant.height) { show(request.variant) }
        let drawn = try module.render(request, into: fresh ? nil : controller)
        let new = drawn !== controller
        if new {
            if let old = controller {
                old.willMove(toParent: nil)
                old.view.removeFromSuperview()
                old.removeFromParent()
            }
            container.addChild(drawn)
            drawn.view.frame = container.view.bounds
            drawn.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
            container.view.addSubview(drawn.view)
            drawn.didMove(toParent: container)
            controller = drawn
        }
        if request.presentation.focus != nil, !window.isKeyWindow { window.makeKey() }
        // A turn of the run loop lets SwiftUI apply the change and run its
        // onAppear and onChange (focus, scroll); then the frame is laid out.
        for _ in 0..<(new ? 2 : 1) {
            RunLoop.main.run(mode: .default, before: Date().addingTimeInterval(0))
            window.layoutIfNeeded()
        }
        settle()
    }

    /// Turns the run loop while a view controller transition, such as a
    /// navigation push, is under way, for at most a second: a frame is of
    /// the state reached, never of the way to it. A scroll indicator's fade
    /// is no transition.
    private func settle() {
        func transitioning(_ controller: UIViewController) -> Bool {
            controller.transitionCoordinator != nil || controller.children.contains(where: transitioning)
                || controller.presentedViewController.map(transitioning) == true
        }
        let deadline = Date().addingTimeInterval(1)
        while transitioning(container), Date() < deadline {
            RunLoop.main.run(mode: .default, before: Date().addingTimeInterval(0.005))
        }
        window.layoutIfNeeded()
    }

    func png(_ rect: Rect? = nil, scale: Int = 2, opaque: Bool = false) throws -> (png: Data, width: Int, height: Int) {
        let whole = window.bounds
        let bounds = rect.map { CGRect(x: $0.x, y: $0.y, width: $0.width, height: $0.height).intersection(whole) } ?? whole
        guard bounds.width >= 1, bounds.height >= 1 else { throw HostError.refused("no bitmap of \(bounds.size) at \(scale)x") }
        let format = UIGraphicsImageRendererFormat(for: container.traitCollection)
        format.scale = CGFloat(scale)
        format.opaque = opaque
        let image = UIGraphicsImageRenderer(bounds: bounds, format: format).image { context in
            if opaque {
                UIColor.systemBackground.resolvedColor(with: container.traitCollection).setFill()
                context.fill(bounds)
            }
            window.drawHierarchy(in: whole, afterScreenUpdates: true)
        }
        guard let png = image.pngData() else { throw HostError.refused("the frame does not encode as PNG") }
        return (png, Int(bounds.width) * scale, Int(bounds.height) * scale)
    }

    func close() {
        controller?.willMove(toParent: nil)
        controller?.view.removeFromSuperview()
        controller?.removeFromParent()
        controller = nil
        window.isHidden = true
        window.rootViewController = nil
    }

    /// Each element of the window carrying an identifier `declared` names,
    /// as a control with its declared role, in reading order.
    func located(_ declared: [String: String], focus: String?) -> [(control: Control, element: NSObject)] {
        let scene = window.bounds
        let fields = textInputs()
        return Canvas.identified(under: window).compactMap { id, element in
            guard let declaredRole = declared[id] else { return nil }
            let frame = self.frame(of: element)
            let traits = element.accessibilityTraits
            let input = (element as? UIView).flatMap(Canvas.textInput) ?? frame.flatMap { input(in: fields, at: $0) }
            let field = input != nil
            let secure = (input as? UITextField)?.isSecureTextEntry ?? false
            let label = element.accessibilityLabel.flatMap { $0.isEmpty ? nil : $0 }
            let shown = element.accessibilityValue.flatMap { $0.isEmpty ? nil : $0 }
            var found: [String] = []
            if traits.contains(.button) { found.append("button") }
            if field { found.append("textField") }
            if secure { found.append("secure") }
            if traits.contains(.notEnabled) { found.append("disabled") }
            if traits.contains(.selected) { found.append("selected") }
            if declaredRole == "row" { found.append("row") }
            if focus == id { found.append("focused") }
            let rect = frame.map { Rect(x: Int($0.minX.rounded()), y: Int($0.minY.rounded()), width: Int($0.width.rounded()), height: Int($0.height.rounded())) } ?? .none
            // Laid out, but where the scene does not show it.
            if frame.map({ !$0.intersects(scene) }) ?? true { found.append("offscreen") }
            let text = (input as? UITextField)?.text ?? (input as? UITextView)?.text
            let control = Control(
                id: id, role: declaredRole, label: label ?? (field ? "" : shown ?? ""),
                value: secure ? nil : (field ? text ?? shown : (label != nil ? shown : nil)), traits: found, rect: rect
            )
            return (control, element)
        }
    }

    /// Presses `element` as an assistive client would: the view's own
    /// action runs. False when it took no activation.
    func press(_ element: NSObject) -> Bool {
        if element.accessibilityActivate() { return true }
        guard let control = element as? UIControl else { return false }
        control.sendActions(for: .touchUpInside)
        return true
    }

    /// The UIKit text input drawn at `element`, made first responder.
    func editor(for element: NSObject) -> FieldEditor? {
        guard let input = (element as? UIView).flatMap(Canvas.textInput) ?? frame(of: element).flatMap({ input(in: textInputs(), at: $0) })
        else { return nil }
        if !window.isKeyWindow { window.makeKey() }
        _ = input.becomeFirstResponder()
        return FieldEditor(input)
    }

    /// Scrolls the scroll view under the scene point `x, y` by `dx, dy`;
    /// false when none is there.
    func scroll(x: Double, y: Double, dx: Double, dy: Double) -> Bool {
        var view = window.hitTest(CGPoint(x: x, y: y), with: nil)
        while let found = view, !(found is UIScrollView) { view = found.superview }
        guard let scroll = view as? UIScrollView else { return false }
        let inset = scroll.adjustedContentInset
        let most = CGPoint(x: max(-inset.left, scroll.contentSize.width - scroll.bounds.width + inset.right),
                           y: max(-inset.top, scroll.contentSize.height - scroll.bounds.height + inset.bottom))
        let to = CGPoint(x: min(max(scroll.contentOffset.x + dx, -inset.left), most.x),
                         y: min(max(scroll.contentOffset.y + dy, -inset.top), most.y))
        scroll.setContentOffset(to, animated: false)
        return true
    }

    /// `element`'s frame in the window's points.
    private func frame(of element: NSObject) -> CGRect? {
        if let view = element as? UIView, view.window === window { return view.convert(view.bounds, to: window) }
        let frame = element.accessibilityFrame
        guard !frame.isNull, !frame.isEmpty || frame.origin != .zero else { return nil }
        return window.convert(frame, from: window.screen.coordinateSpace)
    }

    /// Every text field and text view of the window, with its frame.
    private func textInputs() -> [(input: UIView, frame: CGRect)] {
        func walk(_ view: UIView) -> [UIView] {
            (Canvas.textInput(view).map { [$0] } ?? []) + view.subviews.flatMap(walk)
        }
        return walk(window).map { ($0, $0.convert($0.bounds, to: window)) }
    }

    private func input(in inputs: [(input: UIView, frame: CGRect)], at frame: CGRect) -> UIView? {
        inputs.first { _, shown in
            frame.contains(CGPoint(x: shown.midX, y: shown.midY)) || shown.contains(CGPoint(x: frame.midX, y: frame.midY))
        }?.input
    }

    private static func textInput(_ view: UIView) -> UIView? {
        if let field = view as? UITextField, field.isEnabled { return field }
        if let text = view as? UITextView, text.isEditable { return text }
        return nil
    }

    /// Every element under `root` carrying an accessibility identifier, in
    /// reading order: views, and the elements SwiftUI makes for them.
    static func identified(under root: NSObject) -> [(id: String, element: NSObject)] {
        var found: [(String, NSObject)] = []
        var visited = Set<ObjectIdentifier>()
        func walk(_ element: NSObject) {
            guard visited.insert(ObjectIdentifier(element)).inserted else { return }
            if let id = identifier(element) { found.append((id, element)) }
            for child in children(element) { walk(child) }
        }
        walk(root)
        return found
    }

    /// The element's accessibility identifier, read by selector: SwiftUI's
    /// elements answer it without declaring `UIAccessibilityIdentification`.
    private static func identifier(_ element: NSObject) -> String? {
        guard element.responds(to: NSSelectorFromString("accessibilityIdentifier")),
              let id = element.value(forKey: "accessibilityIdentifier") as? String, !id.isEmpty
        else { return nil }
        return id
    }

    private static func children(_ element: NSObject) -> [NSObject] {
        var children: [NSObject] = []
        if let listed = element.accessibilityElements {
            children = listed.compactMap { $0 as? NSObject }
        } else {
            let count = element.accessibilityElementCount()
            if count != NSNotFound, count > 0 {
                children = (0..<count).compactMap { element.accessibilityElement(at: $0) as? NSObject }
            }
        }
        if let view = element as? UIView {
            let listed = Set(children.map(ObjectIdentifier.init))
            children += view.subviews.filter { !listed.contains(ObjectIdentifier($0)) && !$0.isHidden }
        }
        return children
    }
}

extension SceneHost {
    /// Whether this runtime draws text larger at a larger text size.
    public static var textScales: Bool { Canvas.textScales }

    /// The window scene the iOS host's app draws every session in: set as
    /// the app's scene connects, before the first session opens.
    public static var windowScene: UIWindowScene? {
        get { Canvas.scene }
        set { Canvas.scene = newValue }
    }
}

/// A field's text as the user edits it: UIKit's text input of the field.
@MainActor
struct FieldEditor {
    let input: UIView

    init(_ input: UIView) { self.input = input }

    private var text: (UIView & UITextInput)? { input as? UIView & UITextInput }

    /// Selects the whole text, or puts the caret after it.
    func select(all: Bool) {
        guard let text else { return }
        text.selectedTextRange = text.textRange(from: all ? text.beginningOfDocument : text.endOfDocument, to: text.endOfDocument)
    }

    func insert(_ string: String) {
        guard let text else { return }
        if string.isEmpty, let range = text.selectedTextRange, !range.isEmpty {
            text.deleteBackward()
        } else if !string.isEmpty {
            text.insertText(string)
        }
    }

    /// Return, as the keyboard sends it: a field submits, a text view takes
    /// a line.
    func newline() {
        if let field = input as? UITextField {
            if field.delegate?.textFieldShouldReturn?(field) ?? true { field.sendActions(for: .editingDidEndOnExit) }
        } else {
            text?.insertText("\n")
        }
    }

    func backspace() { text?.deleteBackward() }
}
#endif
