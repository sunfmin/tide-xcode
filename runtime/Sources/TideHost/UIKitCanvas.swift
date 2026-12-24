#if os(iOS)
import SwiftUI
import TideScene
import UIKit

/// What draws a session in the iOS host's app: a UIKit window of its own in
/// the app's window scene, the production view in a `UIHostingController`
/// under a container, in a window that sets the variant's traits: a sheet
/// UIKit presents in it takes them too. Its accessibility
/// elements are read in process; its fields are edited through UIKit's own
/// text input. Nothing here imitates iOS: it is iOS's runtime, on the Mac
/// (docs/adr/0017-ios-host.md).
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
    ///
    /// It writes a preference, and on a loaded Mac cfprefsd has left that
    /// write unanswered for 20 minutes (the reading-log trial, 2026-12-13):
    /// the app writes nothing, and the Mac names where it is, ends it and
    /// launches it once more (`Launched.start`). It is read first, and not
    /// written when an earlier launch left it on. Written on a thread of
    /// its own instead, beside the library's load, the launch hung in dyld
    /// every time (13 of 13 on 2026-12-14): it stays on the main thread.
    private static func enableAccessibility() {
        let library = dlopen("/usr/lib/libAccessibility.dylib", RTLD_NOW) ?? UnsafeMutableRawPointer(bitPattern: -2)
        // Kept from an earlier launch, it is not written again.
        if let read = dlsym(library, "_AXSApplicationAccessibilityEnabled"),
           unsafeBitCast(read, to: (@convention(c) () -> Int32).self)() != 0 { return }
        guard let found = dlsym(library, "_AXSApplicationAccessibilitySetEnabled") else { return }
        unsafeBitCast(found, to: (@convention(c) (Int32) -> Void).self)(1)
    }

    /// Whether UIKit gives its controls their accessibility elements; nil
    /// until the first session's window, which waits for it.
    private static var controlsAnswer: Bool?

    /// Waits until UIKit gives a control its accessibility elements, which
    /// it does some turns after a launch, accessibility on or not: about
    /// 0.5 s (iOS 27.3). A control made before has none, read 0.2 s after
    /// a new one has them too, while SwiftUI's own elements are there: the
    /// first capture after a launch had a sheet's `Stepper` drawn and no
    /// element of it.
    /// For 5 s at most, and once: a capture says where they never came
    /// (`approximations`).
    private static func awaitControls() {
        guard controlsAnswer == nil else { return }
        controlsAnswer = false
        controlsAnswer = Still.wait(within: 5, still: 0, busy: { UIStepper().accessibilityElementCount() == NSNotFound }, shown: { 0 }) {
            RunLoop.main.run(mode: .default, before: Date().addingTimeInterval(0.005))
        }
    }

    let window: UIWindow
    private let container = Container()
    private var controller: UIViewController?
    /// The shown variant's, answered before the window lays out, draws or
    /// is read.
    private var direction = LayoutDirection.leftToRight
    private var locale = Locale.current
    private func beApp() {
        AppDirection.use(direction)
        AppLanguage.use(locale)
    }

    /// The windows of sessions that focus no field: in one, a field refuses
    /// the focus the app gives it, as which has focus is the session's
    /// presentation alone (ADR 0021). A view focuses after its frame is
    /// drawn, so a capture otherwise had it or not by chance, and the
    /// keyboard it brings scrolls the screen. Taken away after, it would
    /// leave a list's selected row in the grey of a list without focus.
    private static let unfocused: NSHashTable<UIWindow> = {
        let selector = #selector(UIResponder.becomeFirstResponder)
        let method = class_getInstanceMethod(UIResponder.self, selector)!
        typealias Become = @convention(c) (UIResponder, Selector) -> Bool
        let become = unsafeBitCast(method_getImplementation(method), to: Become.self)
        let answer: @convention(block) (UIResponder) -> Bool = { responder in
            let refused = MainActor.assumeIsolated {
                responder is any UITextInput && (responder as? UIView)?.window.map(unfocused.contains) == true
            }
            return refused ? false : become(responder, selector)
        }
        method_setImplementation(method, imp_implementationWithBlock(answer))
        return .weakObjects()
    }()

    /// Under the session's window, what UIKit asks which of its views to
    /// focus: a list's selected row, as the user who opened it left it.
    /// Unasked, UIKit chooses for itself: right to left (iOS 27.2) the
    /// opened item's field over the list, and then focuses neither.
    private final class Container: UIViewController {
        override var preferredFocusEnvironments: [any UIFocusEnvironment] {
            func selected(_ view: UIView) -> UIView? {
                let list = view as? UICollectionView
                return list?.indexPathsForSelectedItems?.lazy.compactMap { list?.cellForItem(at: $0) }.first
                    ?? view.subviews.lazy.compactMap(selected).first
            }
            return selected(view).map { [$0] } ?? super.preferredFocusEnvironments
        }

        /// Whether the view has been laid out since a drawn one was added.
        var laidOut = false
        override func viewDidLayoutSubviews() {
            super.viewDidLayoutSubviews()
            laidOut = true
        }
    }

    /// Gives the window's list the focus UIKit would in its own time, when
    /// the session focuses no field: a list without it fills its selected
    /// row grey, not in the tint. The windows share their scene's one focus,
    /// so a session drawn later takes it, and a capture asks again.
    private func focusList() {
        guard Canvas.unfocused.contains(window), let system = UIFocusSystem.focusSystem(for: window) else { return }
        if (system.focusedItem as? UIView)?.window !== window {
            // UIKit hears no request of a window while another has focus.
            if system.focusedItem != nil { window.makeKey() }
            system.requestFocusUpdate(to: window)
        }
        system.updateFocusIfNeeded()
    }

    /// `whole` is the macOS host's: an iOS window has no bars of its own.
    init(_ variant: Variant, whole: Bool) {
        Canvas.awaitControls()
        window = Canvas.scene.map { UIWindow(windowScene: $0) } ?? UIWindow(frame: .zero)
        window.rootViewController = container
        show(variant)
        window.isHidden = false
    }

    /// What a capture of `variant` in the iOS host's app does not show as
    /// the device would.
    static func approximations(of variant: Variant) -> [String] {
        let idiom = UIDevice.current.userInterfaceIdiom
        let device = idiom == .phone ? "iPhone" : "iPad"
        var found: [String]
        if ProcessInfo.processInfo.isiOSAppOnMac {
            found = [
                "iOS's UIKit and SwiftUI on a Mac with Apple silicon (an iOS app on the Mac, \(device) idiom), not on \(variant.platform) hardware",
                "the window is the variant's size in points; the scene's own screen is the Mac's, at scale \(Int(Canvas.scene?.screen.scale ?? 0))",
                "no safe areas, status bar, home indicator or Dynamic Island: the window's safe area is the Mac's",
                "no software keyboard: text is typed through UIKit's text input",
                "no touch, haptics or device sensors",
            ]
        } else {
            // On the device or in a simulator of it: its screen and safe
            // area are its own.
            let screen = Canvas.scene?.screen.bounds.size ?? .zero
            found = screen == CGSize(width: variant.width, height: variant.height) ? [] : [
                "the window is the variant's size in points (\(Int(variant.width))×\(Int(variant.height))) on this \(device)'s screen of \(Int(screen.width))×\(Int(screen.height)), at its origin"
            ]
            if HostRuntime.simulated {
                found.insert("iOS's UIKit and SwiftUI in an iOS simulator of \(HostRuntime.model) on a Mac, not on \(variant.platform) hardware: no status bar, home indicator or Dynamic Island drawn, the GPU the Mac's", at: 0)
                found += Evidence.simulatorLacks(variant, screen: screen)
            }
            found.append("controls are pressed and typed into through accessibility and UIKit's text input, not by touch")
        }
        found.append("a field the app focuses itself is captured without focus, its cursor and keyboard: only the session's own focus is drawn")
        if controlsAnswer == false {
            found.append("a UIKit control SwiftUI draws, such as a `Stepper`, may be missing from the elements: UIKit gave none its accessibility elements within 5 s of the first session")
        }
        if variant.dynamicTypeSize != .large, !Canvas.textScales {
            found.append("text size \(variant.textSize) asked, but this runtime draws every text size as Large (measured at launch): text growth and wrapping at \(variant.textSize) stay pending on a device")
        }
        if variant.platform != "Mac", variant.phone != (idiom == .phone) {
            let width = variant.regularWidth ? "regular" : "compact"
            found.append("the \(variant.platform) idiom and \(width) width are trait overrides on the session's window; the process's device idiom is \(device)")
        }
        if variant.layoutDirection == .rightToLeft, !AppDirection.available {
            found.append("an empty field's prompt and the navigation bar's back button may be laid out left to right: this iOS does not ask for the app's direction where the host answers it")
        }
        return found + AppLanguage.approximations(of: Locale(identifier: variant.locale))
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

    /// Unfolds an iPhone Duo's simulator for its inner display and folds it
    /// for its outer one, turned as `variant` stands: its scene then shows on
    /// that display, its screen `variant`'s size.
    private func stand(_ variant: Variant) {
        guard HostRuntime.simulated, variant.platform == "iPhone Duo", let scene = Canvas.scene else { return }
        Hinge.stand(scene, at: CGSize(width: variant.width, height: variant.height))
    }

    /// Sizes the window as `variant` and sets the traits it stands for:
    /// size classes, idiom, appearance, text size and layout direction,
    /// which its navigation and split view bars take. On the window, not
    /// the container: a controller UIKit presents, a `.sheet`'s, inherits
    /// the window's traits and not the presenter's (`SimulatorTests`).
    func show(_ variant: Variant) {
        stand(variant)
        direction = variant.layoutDirection
        locale = Locale(identifier: variant.locale)
        beApp()
        window.frame = CGRect(x: 0, y: 0, width: variant.width, height: variant.height)
        window.traitOverrides.horizontalSizeClass = variant.regularWidth ? .regular : .compact
        window.traitOverrides.verticalSizeClass = .regular
        window.traitOverrides.userInterfaceIdiom = variant.phone ? .phone : (variant.platform == "Mac" ? .mac : .pad)
        window.traitOverrides.userInterfaceStyle = variant.dark ? .dark : .light
        window.traitOverrides.preferredContentSizeCategory = UIContentSizeCategory(variant.dynamicTypeSize)
        window.traitOverrides.layoutDirection = UITraitEnvironmentLayoutDirection(variant.layoutDirection)
        AppLanguage.give(window, locale)
        window.overrideUserInterfaceStyle = variant.dark ? .dark : .light
    }

    /// Draws `request` until the frame is laid out.
    func draw(_ module: LoadedModule, _ request: RenderRequest, fresh: Bool, of scenario: String) throws {
        beApp()
        // Another session's variant may have folded it since.
        stand(request.variant)
        if window.frame.size != CGSize(width: request.variant.width, height: request.variant.height) { show(request.variant) }
        if request.presentation.focus == nil { Canvas.unfocused.add(window) } else { Canvas.unfocused.remove(window) }
        let drawn = try module.render(request, into: fresh ? nil : controller)
        let new = drawn !== controller
        if new {
            detach()
            container.addChild(drawn)
            drawn.view.frame = container.view.bounds
            drawn.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
            container.view.addSubview(drawn.view)
            drawn.didMove(toParent: container)
            controller = drawn
            container.laidOut = false
        }
        if request.presentation.focus != nil, !window.isKeyWindow { window.makeKey() }
        // UIKit lays a new view out first, in an update of its own, which
        // comes with the display's next frame: an inspector the state opens
        // is in that layout. One forced before it has none, and takes there
        // the scroll a view asks for as it appears, at the window's whole
        // width: 8 of 24 captures of an opened item had its row past the edge
        // of the list the inspector then narrowed (iPhone Duo's inner
        // display, iOS 27.3), and none since.
        if new {
            Still.wait(within: 1, still: 0, busy: { !container.laidOut }, shown: { 0 }) {
                RunLoop.main.run(mode: .default, before: Date().addingTimeInterval(0.005))
            }
        }
        // A turn of the run loop lets SwiftUI apply the change and run its
        // onAppear and onChange (focus, scroll); then the frame is laid out.
        for _ in 0..<(new ? 2 : 1) {
            RunLoop.main.run(mode: .default, before: Date().addingTimeInterval(0))
            window.layoutIfNeeded()
        }
        settle()
        if new { openInspector(request.variant) }
    }

    /// Presents as a sheet an `.inspector` the state opened, at compact
    /// width. SwiftUI presents one so only as it opens there: one the state
    /// starts open was drawn nowhere, its split view collapsed and nothing
    /// presented, as with one closed (a 2026-12-21 QA trial's iPhone
    /// captures of an opened item, iOS 27 simulator). Drawn at regular
    /// width first, a column, then at compact, it is presented, as an iPad
    /// window narrowed shows it, and a closed one stays closed
    /// (`SimulatorTests`).
    private func openInspector(_ variant: Variant) {
        guard #available(iOS 26, *), !variant.regularWidth, container.presentedViewController == nil,
              splitViews().contains(where: { $0.isCollapsed && $0.viewController(for: .inspector) != nil }) else { return }
        for width in [UIUserInterfaceSizeClass.regular, .compact] {
            window.traitOverrides.horizontalSizeClass = width
            for _ in 0..<3 {
                RunLoop.main.run(mode: .default, before: Date().addingTimeInterval(0.01))
                window.layoutIfNeeded()
            }
        }
        settle()
    }

    /// How long the controllers shown hold still before a frame is drawn:
    /// three of the display's frames, as four turns of the run loop can
    /// pass in one.
    static let stillFor: TimeInterval = 0.05

    /// Turns the run loop while a view controller transition, such as a
    /// navigation push, is under way, or a bar whose title is inline still
    /// has its large title's height, for at most a second: a frame is of
    /// the state reached, never of the way to it. A scroll indicator's fade
    /// is no transition. Nor is a frame drawn until the controllers shown
    /// have held still for `stillFor`.
    private func settle() {
        func transitioning(_ controller: UIViewController) -> Bool {
            controller.transitionCoordinator != nil || controller.children.contains(where: transitioning)
                || controller.presentedViewController.map(transitioning) == true
        }
        // UIKit lowers such a bar a turn or two after it is laid out, in no
        // transition: 4 of 300 iPad captures read 106 pt for 54 (iOS 27.2).
        func lowering(_ view: UIView) -> Bool {
            guard let bar = view as? UINavigationBar else { return view.subviews.contains(where: lowering) }
            return bar.topItem?.largeTitleDisplayMode == .never && bar.bounds.height > bar.sizeThatFits(bar.bounds.size).height + 0.5
        }
        // The controllers drawn in the window, presented ones among them,
        // each where it is drawn. SwiftUI shows an inspector or a sheet the
        // state asks for some turns after the state, before any transition
        // begins, and slides an inspector's column in with no transition: 5
        // to 20 of 48 captures of an opened item drew none, and 1 of 96 when
        // they held still for four turns (iOS 27.2).
        func shown(_ controller: UIViewController) -> [String] {
            guard controller.isViewLoaded, let view = controller.view, view.window === window, !view.isHidden else { return [] }
            return ["\(ObjectIdentifier(controller)) \(view.convert(view.bounds, to: window))"]
                + controller.children.flatMap(shown) + (controller.presentedViewController.map(shown) ?? [])
        }
        Still.wait(within: 1, still: Self.stillFor, busy: { transitioning(container) || lowering(window) }, shown: { shown(container) }) {
            RunLoop.main.run(mode: .default, before: Date().addingTimeInterval(0.005))
        }
        window.layoutIfNeeded()
        focusList()
    }

    /// One turn of the run loop, waiting a few milliseconds for work queued
    /// on it (a binding's update, a field's text reaching its element),
    /// then the frame laid out.
    func turn() {
        beApp()
        RunLoop.main.run(mode: .default, before: Date().addingTimeInterval(0.005))
        window.layoutIfNeeded()
    }

    func png(_ rect: Rect? = nil, scale: Int = 2, opaque: Bool = false) throws -> (png: Data, width: Int, height: Int) {
        let whole = window.bounds
        let bounds = rect.map { CGRect(x: $0.x, y: $0.y, width: $0.width, height: $0.height).intersection(whole) } ?? whole
        beApp()
        focusList()
        guard bounds.width >= 1, bounds.height >= 1 else { throw HostError.refused("no bitmap of \(bounds.size) at \(scale)x") }
        for split in splitViews() { Canvas.stopBleed(under: split.view.layer) }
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

    /// Takes from each glass under `layer` what the content beside it bleeds
    /// into it: the screen blurs that away, and `drawHierarchy` draws it
    /// unblurred, a readable copy (ADR 0036). Its tint stays. UIKit sets it
    /// with the glass, so every frame asks again.
    private static func stopBleed(under layer: CALayer) {
        let bleed = "filters.glassBackground.inputBleedAmount"
        if let amount = layer.value(forKeyPath: bleed) as? Double, amount != 0 { layer.setValue(0, forKeyPath: bleed) }
        layer.sublayers?.forEach(stopBleed)
    }

    /// Takes the drawn controller out of the container.
    private func detach() {
        controller?.willMove(toParent: nil)
        controller?.view.removeFromSuperview()
        controller?.removeFromParent()
        controller = nil
    }

    func close() {
        detach()
        window.isHidden = true
        window.rootViewController = nil
    }

    /// What is presented that `png` does not draw: none is named, as UIKit
    /// presents a sheet, a popover and an alert in the session's own
    /// window, which `png` draws whole: a sheet is drawn and read on the
    /// iOS host (`IOSHostTests`) and in a leased simulator
    /// (`SimulatorTests`), and so is an `.inspector` at compact width
    /// (`openInspector`); a popover and an alert are not yet measured.
    var undrawn: [String] { [] }

    /// The IDs of the elements the last `found` read that the app draws with
    /// a label and neither a role nor a value (no trait, as a drawing made
    /// one element is): none of `found`, as VoiceOver reads them as nothing
    /// but their label.
    private(set) var roleless: [String]? = []

    /// The layers a `TextRenderer` draws the texts last `found` in.
    private var rendered: [CALayer] = []

    /// iOS has no window title bar to clear.
    var barCleared: Bool? { nil }
    var barFoot: Int? { nil }

    /// The maps the window draws live, in sight.
    var maps: [UIView] {
        guard let kind = LiveMap.view else { return [] }
        func maps(in view: UIView) -> [UIView] {
            if view.isHidden || view.alpha < 0.01 { return [] }
            return view.isKind(of: kind) ? [view] : view.subviews.flatMap(maps)
        }
        return maps(in: window).filter { $0.convert($0.bounds, to: window).intersects(window.bounds) }
    }

    /// `view`'s own picture, whatever is drawn over it.
    func picture(_ view: UIView) -> Data? {
        let format = UIGraphicsImageRendererFormat(for: container.traitCollection)
        format.scale = 1
        return UIGraphicsImageRenderer(bounds: view.bounds, format: format).pngData { _ in
            view.drawHierarchy(in: view.bounds, afterScreenUpdates: true)
        }
    }

    /// The scene's size in points.
    var size: CGSize { window.bounds.size }

    /// Whether the drawn view takes the dark appearance.
    var dark: Bool { (controller ?? container).traitCollection.userInterfaceStyle == .dark }

    /// What the window's accessibility elements carrying an identifier
    /// read, in reading order.
    func readings() -> [Reading] {
        beApp()
        let fields = textInputs()
        return Canvas.identified(under: window).map { id, element in
            let frame = self.frame(of: element)
            let traits = element.accessibilityTraits
            let input = textInput(of: element, among: fields)
            let text = (input as? UITextField)?.text ?? (input as? UITextView)?.text
            let shown = element.accessibilityValue.flatMap { $0.isEmpty ? nil : $0 }
            return Reading(
                id: id, element: element, button: traits.contains(.button), field: input != nil,
                secure: (input as? UITextField)?.isSecureTextEntry ?? false,
                disabled: traits.contains(.notEnabled), selected: traits.contains(.selected),
                label: element.accessibilityLabel.flatMap { $0.isEmpty ? nil : $0 },
                shown: input != nil ? text ?? shown : shown, frame: frame
            )
        }
    }

    /// Every element of the window as the evidence reads it: each
    /// accessibility element by its traits (a header a heading, the
    /// navigation bar's back button `back`), the bars UIKit draws
    /// `toolbar`, the shown primary column of a split view the `sidebar`,
    /// and as `container`s the drawn view, its scroll views and their cells.
    /// A screen a sheet covers is none of it: no touch and no VoiceOver
    /// reaches it, and its own scenario captures it.
    func found() -> [Found] {
        beApp()
        focusList()
        var found: [Found] = []
        var roleless: [String] = []
        rendered = []
        // The found elements that are stock UIKit controls, by index.
        var stock: [Int] = []
        let covered = self.covered()
        var visited = Set(covered.map(ObjectIdentifier.init))
        // The navigation bars' items SwiftUI draws, each its frame and the
        // weights of its text: their accessibility elements are no views.
        var barItems: [(frame: CGRect, weights: [Double])] = []
        let fields = textInputs()
        func box(_ view: UIView) -> CGRect { view.convert(view.bounds, to: window) }
        let indicators = Canvas.indicators(in: window).map { (view: $0, frame: box($0)) }
        let texts = Canvas.layers(under: window.layer, where: Drawings.drawsWords)
        let drawings = Canvas.layers(under: window.layer, where: Drawings.isRendered)
        // An element under an accessibility element is none of its own, as
        // VoiceOver reads it; a view drawn fully transparent shows nothing.
        func walk(_ element: NSObject, bar: Bool, within: Bool, stepper: Bool, segmented: Bool, scrolls: [ObjectIdentifier], port: CGRect) {
            guard visited.insert(ObjectIdentifier(element)).inserted else { return }
            if let view = element as? UIView, view.alpha < 0.01 { return }
            var bar = bar
            let stepper = stepper || element is UIStepper
            let segmented = segmented || element is UISegmentedControl
            let id = Canvas.identifier(element)
            if let view = element as? UIView {
                if let navigation = view as? UINavigationBar {
                    barItems += (navigation.items ?? []).flatMap { ($0.leadingItemGroups + $0.trailingItemGroups).flatMap(\.barButtonItems) }
                        .compactMap { item in item.customView.map { (box($0), Canvas.textWeights(of: item)) } }
                }
                if view is UINavigationBar || view is UIToolbar {
                    found.append(Found(id: view is UINavigationBar ? "navigation-bar" : nil, role: "toolbar", frame: box(view)))
                    bar = true
                } else if Evidence.isContainer(
                    controllersView: view === controller?.view, scrollView: view is UIScrollView,
                    textView: view is UITextView, cell: view is UICollectionViewCell || view is UITableViewCell
                ) {
                    // UIKit gives a List's or Form's section header the
                    // trait on its cell whatever it holds; SwiftUI gives it
                    // to a `Text` in it and not to a `Label` (iOS 27.2).
                    found.append(Found(id: id, role: "container", frame: box(view), heading: view.accessibilityTraits.contains(.header), port: port, radius: Canvas.radius(of: view)))
                }
                // One control: its days and its wheels are the system's.
                if let picker = view as? UIDatePicker {
                    let shown = picker.subviews.first
                    if !within {
                        found.append(Found(
                            id: id, role: "picker", label: [picker, shown].lazy.compactMap { $0?.accessibilityLabel }.first { !$0.isEmpty },
                            value: shown?.accessibilityValue.flatMap { $0.isEmpty ? nil : $0 }, frame: box(picker), enabled: picker.isEnabled, port: port
                        ))
                    }
                    return
                }
            }
            // A chart is one element whatever it draws, its marks its own:
            // its label and its value the app's, as VoiceOver reads them.
            if !within, Evidence.isChart(element, leaf: element.isAccessibilityElement), let frame = frame(of: element) {
                found.append(Found(
                    id: id, role: "chart", label: element.accessibilityLabel.flatMap { $0.isEmpty ? nil : $0 },
                    value: element.accessibilityValue.flatMap { $0.isEmpty ? nil : $0 }, frame: frame, scrolls: scrolls, port: port
                ))
                return
            }
            // SwiftUI's `ProgressView` is an element over its indicator's own.
            if !within, element.isAccessibilityElement, !Canvas.isIndicator(element), let frame = frame(of: element) {
                let traits = element.accessibilityTraits
                let label = element.accessibilityLabel.flatMap { $0.isEmpty ? nil : $0 }
                let input = textInput(of: element, among: fields)
                let prompt = input.flatMap(Canvas.prompt)
                var role: String?
                if input != nil { role = "text_field" }
                else if Evidence.isBack(id, bar: bar, button: traits.contains(.button)) { role = "back" }
                // A menu `Picker`'s button, never a `Menu`'s.
                else if (element as? UIButton)?.changesSelectionAsPrimaryAction == true { role = "picker" }
                // A segment is a choice, as the Mac's is, though UIKit gives
                // it a button's trait (iOS 27.2).
                else if segmented, traits.contains(.button) { role = "tab" }
                else if traits.contains(.button) { role = traits.contains(.toggleButton) ? "toggle" : "button" }
                else if traits.contains(.link) { role = "link" }
                else if traits.contains(.adjustable) { role = "slider" }
                else if traits.contains(.image) { role = "image" }
                else if traits.contains(.header) || traits.contains(.staticText) { role = "text" }
                // SwiftUI gives a `ProgressView` and a `Gauge` a value and no
                // trait that says what they are (iOS 27.2).
                else if element.accessibilityValue?.isEmpty == false { role = "progress" }
                if let role {
                    let indicator = role == "progress" ? indicators.first { Evidence.holds(frame, $0.frame) } : nil
                    // A control's drawn texts, not a container's, which may
                    // hold every one of the window.
                    let named = element.accessibilityAttributedLabel.map { Evidence.symbolsAsDrawn($0, label: label ?? "") }
                    let drawn = Evidence.brokenControls.contains(role)
                        ? texts.filter { frame.insetBy(dx: -1, dy: -1).contains($0.frame) }.flatMap { DrawnFonts.of($0.layer) } : []
                    let said = role == "progress"
                        ? named.map { Evidence.message($0, indicator: indicator?.view.accessibilityLabel) }
                        : Canvas.relabelled(named, drawn: drawn)
                    let text = Evidence.text(
                        role: role, input: (input as? UITextField)?.text ?? (input as? UITextView)?.text,
                        label: role == "progress" ? said.flatMap { $0.length > 0 ? $0.string : nil } : label
                    )
                    // A spinner's value, "1", says only that it turns.
                    let unsaid = role == "text_field" || indicator?.view is UIActivityIndicatorView
                    let isStock = Canvas.stockControls.contains(where: { type(of: element).isSubclass(of: $0) })
                    if isStock { stock.append(found.count) }
                    // UIKit's own label, a bar's title or a prompt, holds what
                    // it draws; a stock control's, or its part's, none it draws.
                    let words = (prompt ?? element as? UILabel)?.attributedText
                        ?? (!Evidence.brokenControls.contains(role) ? Canvas.drawn(said) : isStock || stepper ? nil : Canvas.drawnPieces(said))
                    let shown = input.flatMap { input in prompt.map { promptFrame($0, in: input) } }
                    let own = role == "text" ? Drawings.rendered(in: frame, joining: words.map { Evidence.pieces(of: $0).count } ?? 1, of: drawings) : (layers: [], box: nil)
                    rendered += own.layers
                    let set = AppLanguage.asDrawn(words ?? Canvas.drawnPieces(said), in: locale, by: texts.filter { !Evidence.own([$0.frame], in: frame).isEmpty }.map(\.layer) + own.layers)
                    let misfit = Evidence.misfit(role: role, words == nil ? nil : set.words, prompt: prompt != nil, oneLine: (element as? UILabel)?.numberOfLines == 1, in: CGSize(width: (shown ?? frame).width, height: (own.box ?? shown ?? frame).height))
                    let holders = (element as? UIView)?.superview.map { sequence(first: $0, next: \.superview).map { String(describing: type(of: $0)) } } ?? []
                    let fonts = Canvas.fonts(of: element, said: said, input: prompt ?? input)
                    let title = Evidence.isTitle(role: role, heading: traits.contains(.header), bar: bar, holders: holders)
                    found.append(Found(
                        id: Evidence.id(id, role: role, title: title),
                        role: role, label: label, text: text,
                        prompt: prompt?.text,
                        value: unsaid ? nil : element.accessibilityValue.flatMap { $0.isEmpty ? nil : $0 },
                        frame: frame,
                        enabled: !traits.contains(.notEnabled), heading: traits.contains(.header) || title,
                        selected: traits.contains(.selected),
                        part: stepper, multiline: input is UITextView,
                        // A `UITextField`, one line by design, its value past it: the rules judge it only in a thread's docked reply.
                        truncated: role == "picker" ? (element as? UIView).map(Canvas.cut) ?? false
                            : (input as? UITextView).map(Canvas.heldToALine) ?? (input as? UITextField).map { Evidence.line($0.attributedText ?? NSAttributedString()).width > $0.textRect(forBounds: $0.bounds).width + 1 } ?? false,
                        broken: misfit.broken,
                        overflows: misfit.overflows, drawnCut: set.cut, needs: misfit.needs, wraps: misfit.wraps, drawnTexts: misfit.drawnTexts, joined: set.words.map(Evidence.pieces) ?? [],
                        hit: Evidence.measuresHit(bar: bar, role: role) ? touched(element, drawn: frame) : nil,
                        confirmation: Evidence.confirms(
                            bar: bar, role: role,
                            weights: (element as? UIView).map(Canvas.labelWeights)
                                ?? barItems.first { $0.frame.contains(CGPoint(x: frame.midX, y: frame.midY)) }?.weights ?? []
                        ),
                        font: TextFont.least(fonts)?.drawing(words), largest: (fonts.map(\.points) + drawn.map(\.points)).max(),
                        indicator: indicator?.frame,
                        // UIKit draws a segment's in a label of its own, which
                        // `Drawings` places nowhere: off its frame, its
                        // color would be two of the ground's.
                        words: role == "tab" ? .null : own.box ?? shown,
                        // A large title is the bar's, drawn over its glass,
                        // though UIKit puts it in the list's scroll view
                        // (iOS 27.3): it scrolls under no bar.
                        scrolls: title ? [] : scrolls, port: port
                    ))
                } else if let id, label != nil, !roleless.contains(id) {
                    roleless.append(id)
                }
            }
            let scroll = element as? UIScrollView
            let inner = scroll.map { scrolls + [ObjectIdentifier($0)] } ?? scrolls
            // One made not to clip (`.scrollClipDisabled()`) draws past itself.
            let open = scroll.flatMap { $0.clipsToBounds ? port.intersection(box($0)) : nil } ?? port
            for child in Canvas.children(element) { walk(child, bar: bar, within: within || element.isAccessibilityElement, stepper: stepper, segmented: segmented, scrolls: inner, port: open) }
        }
        walk(window, bar: false, within: false, stepper: false, segmented: false, scrolls: [], port: .infinite)
        Evidence.nameParts(&found, stock: stock)
        found = Evidence.withoutSelectionEchoes(found)
        found += sidebars(besides: covered).map { Found(id: nil, role: "sidebar", frame: $0.frame) }
        self.roleless = roleless
        return found
    }

    /// Whether a one-line label drawn in `view`, a menu `Picker`'s value,
    /// needs more width than it has: UIKit cuts it in its middle.
    private static func cut(_ view: UIView) -> Bool {
        if let label = view as? UILabel, label.numberOfLines == 1, label.intrinsicContentSize.width > label.bounds.width + 0.5 { return true }
        return view.subviews.contains(where: cut)
    }

    /// Whether a field of a vertical axis, which grows with its lines, is
    /// held to one its words do not fit.
    private static func heldToALine(_ view: UITextView) -> Bool {
        Evidence.overflows(view.attributedText, in: view.bounds.inset(by: view.textContainerInset).insetBy(dx: view.textContainer.lineFragmentPadding, dy: 0).size)
    }

    /// Whether `element` is a spinner or a bar UIKit draws.
    private static func isIndicator(_ element: NSObject) -> Bool { element is UIActivityIndicatorView || element is UIProgressView }

    /// The spinners and bars shown in `view`.
    private static func indicators(in view: UIView) -> [UIView] {
        view.isHidden ? [] : isIndicator(view) ? [view] : view.subviews.flatMap(indicators)
    }

    /// The text SwiftUI draws for an element in the fonts it is drawn in, as
    /// its attributed `label` names them (iOS 27.2); nil where a font is not
    /// named, or is none this process can make.
    private static func drawn(_ label: NSAttributedString?) -> NSAttributedString? {
        guard let label, label.length > 0 else { return nil }
        let text = NSMutableAttributedString(string: label.string)
        var known = true
        label.enumerateAttributes(in: NSRange(location: 0, length: label.length)) { tokens, range, _ in
            guard let name = tokens[NSAttributedString.Key("UIAccessibilityTokenFontName")] as? String,
                  let size = tokens[NSAttributedString.Key("UIAccessibilityTokenFontSize")] as? Double,
                  let font = font(named: name, size: size) else { known = false; return }
            text.addAttribute(.font, value: font, range: range)
        }
        return known ? text : nil
    }

    /// Each layer under `root` that is `wanted`, with its frame in `root`'s
    /// points.
    private static func layers(under root: CALayer, where wanted: @escaping (CALayer) -> Bool) -> [(frame: CGRect, layer: CALayer)] {
        func walk(_ layer: CALayer) -> [(frame: CGRect, layer: CALayer)] {
            (wanted(layer) ? [(layer.convert(layer.bounds, to: root), layer)] : []) + (layer.sublayers ?? []).flatMap(walk)
        }
        return walk(root)
    }

    /// A control's attributed `label` in the fonts it draws: iOS says one
    /// set by `.accessibilityLabel` in the body's 17 pt regular, whatever
    /// the control draws (iOS 27.2), and a text whose font is set on a
    /// `Group` around it as well. Where a font of the texts `drawn` in its frame is not the
    /// label's, each of its runs is named the font `DrawnFonts.drawing`
    /// gives it; a run of no attributes, parting the texts it joins
    /// (`Evidence.pieces`), stays so.
    private static func relabelled(_ label: NSAttributedString?, drawn: [(name: String, points: Double)]) -> NSAttributedString? {
        guard let label, label.length > 0 else { return label }
        let name = NSAttributedString.Key("UIAccessibilityTokenFontName"), size = NSAttributedString.Key("UIAccessibilityTokenFontSize")
        var runs: [(range: NSRange, font: (name: String, points: Double)?)] = []
        label.enumerateAttributes(in: NSRange(location: 0, length: label.length)) { tokens, range, _ in
            if tokens.isEmpty { return }
            runs.append((range, (tokens[name] as? String).flatMap { font in (tokens[size] as? Double).map { (font, $0) } }))
        }
        guard let fonts = DrawnFonts.drawing(said: runs.map(\.font), shown: drawn) else { return label }
        let relabelled = NSMutableAttributedString(attributedString: label)
        for (run, font) in zip(runs, fonts) { relabelled.addAttributes([name: font.name, size: font.points], range: run.range) }
        return relabelled
    }

    /// The texts a control's `label` joins (`Evidence.pieces`), each as
    /// `drawn`, parted as there: one whose font is not named is left out.
    private static func drawnPieces(_ label: NSAttributedString?) -> NSAttributedString? {
        let pieces = label.map(Evidence.pieces)?.compactMap(drawn) ?? []
        return pieces.isEmpty ? nil : Evidence.joined(pieces)
    }

    /// The fonts `element`'s text is drawn in: its `input`'s, a field or the
    /// prompt in it, that of the labels UIKit draws in it, or as what it
    /// `said`, its attributed label, names it.
    private static func fonts(of element: NSObject, said: NSAttributedString?, input: UIView?) -> [TextFont] {
        func labels(_ view: UIView) -> [UIFont] { ((view as? UILabel)?.font).map { [$0] } ?? view.subviews.flatMap(labels) }
        let drawn = ((input as? UITextField)?.font ?? (input as? UITextView)?.font ?? (input as? UILabel)?.font).map { [$0] } ?? (element as? UIView).map(labels) ?? []
        let fonts = drawn.map { TextFont(name: $0.fontName, points: $0.pointSize) }
        return fonts.isEmpty ? TextFont.fonts(of: said) { tokens in
            guard let name = tokens[NSAttributedString.Key("UIAccessibilityTokenFontName")] as? String,
                  let size = tokens[NSAttributedString.Key("UIAccessibilityTokenFontSize")] as? Double else { return nil }
            return (name, size)
        } : fonts
    }

    /// The font `name` names: the system's (`.SFUI-Semibold`) by its weight
    /// and design, as UIKit makes none by such a name.
    private static func font(named name: String, size: CGFloat) -> UIFont? {
        guard name.hasPrefix(".") else { return UIFont(name: name, size: size) }
        let weights: [(String, UIFont.Weight)] = [
            ("Ultralight", .ultraLight), ("Thin", .thin), ("Light", .light), ("Medium", .medium),
            ("Semibold", .semibold), ("Bold", .bold), ("Heavy", .heavy), ("Black", .black),
        ]
        let designs: [(String, UIFontDescriptor.SystemDesign)] = [("Rounded", .rounded), ("Mono", .monospaced), ("NewYork", .serif), ("Serif", .serif)]
        let font = UIFont.systemFont(ofSize: size, weight: weights.first { name.contains($0.0) }?.1 ?? .regular)
        let design = designs.first { name.contains($0.0) }?.1
        return design.flatMap(font.fontDescriptor.withDesign).map { UIFont(descriptor: $0, size: size) } ?? font
    }

    /// The weight (`UIFont.Weight`) of each label drawn in `view`.
    private static func labelWeights(_ view: UIView) -> [Double] {
        (weight((view as? UILabel)?.font).map { [$0] } ?? []) + view.subviews.flatMap(labelWeights)
    }

    /// The weight of each font of the text a bar item SwiftUI hosts draws
    /// with no `UILabel`: the attributed text its `platformItem` holds
    /// (iOS 27.2), read by reflection. None when it holds none.
    private static func textWeights(of item: UIBarButtonItem) -> [Double] {
        func text(_ value: Any, depth: Int) -> NSAttributedString? {
            value as? NSAttributedString
                ?? (depth > 0 ? Mirror(reflecting: value).children.lazy.compactMap { text($0.value, depth: depth - 1) }.first : nil)
        }
        let platform = sequence(first: Mirror(reflecting: item), next: \.superclassMirror).lazy
            .compactMap { $0.children.first { $0.label == "platformItem" } }.first
        guard let drawn = platform.flatMap({ text($0.value, depth: 3) }) else { return [] }
        var weights: [Double] = []
        drawn.enumerateAttribute(.font, in: NSRange(location: 0, length: drawn.length)) { font, _, _ in weights += weight(font).map { [$0] } ?? [] }
        return weights
    }

    /// A font's weight (`UIFont.Weight`), as its traits read it back.
    private static func weight(_ font: Any?) -> Double? {
        ((font as? UIFont)?.fontDescriptor.object(forKey: .traits) as? [UIFontDescriptor.TraitKey: Any])?[.weight] as? Double
    }

    /// The UIKit controls SwiftUI draws inside a control's own element: a
    /// `Toggle`'s switch beside the label of its `Form` row.
    private static let stockControls: [AnyClass] = [UISwitch.self]

    /// The largest radius of the corners `view` is clipped to, by itself or
    /// by a view of its frame around it, as a sheet's drop shadow view clips
    /// all it holds; 0 before iOS 26, where no view tells it.
    private static func radius(of view: UIView) -> CGFloat {
        guard #available(iOS 26, *) else { return 0 }
        func box(_ view: UIView) -> CGRect { view.convert(view.bounds, to: nil) }
        let whole = box(view)
        return sequence(first: view, next: \.superview).prefix { whole.insetBy(dx: -0.5, dy: -0.5).contains(box($0)) && box($0).insetBy(dx: -0.5, dy: -0.5).contains(whole) }
            .filter(\.clipsToBounds)
            .flatMap { clip in [UIRectCorner.topLeft, .topRight, .bottomLeft, .bottomRight].map { clip.effectiveRadius(corner: $0) } }.max() ?? 0
    }

    /// The window's layers a later one covers: UIKit draws each presentation
    /// in a subview of the window, and a sheet's, dimming what is behind it,
    /// takes every touch of the window. One that lets touches through (a
    /// sheet undimmed at its detent) covers none.
    private func covered() -> [UIView] {
        let whole = window.bounds.insetBy(dx: 1, dy: 1)
        let corners = [whole.minX, whole.maxX].flatMap { x in [whole.minY, whole.maxY].map { CGPoint(x: x, y: $0) } }
        let layers = window.subviews
        let front = layers.lastIndex { layer in
            corners.allSatisfy { layer.hitTest(layer.convert($0, from: window), with: nil) != nil }
        }
        return Array(layers[..<(front ?? 0)])
    }

    /// Where the window draws its pictures and its words, in its points,
    /// outside the layers `covered`.
    var drawings: Drawings { Drawings(under: window.layer, besides: covered().map(\.layer), rendered: rendered) }

    /// What `element` is drawn in: the innermost scroll view around it, or
    /// in none the window's layer, as `covered` has them. A text view scrolls
    /// its own lines alone.
    private func ground(of element: NSObject) -> UIView? {
        var at: NSObject? = element
        while let here = at {
            if let view = here as? UIView {
                if view.superview === window { return view }
                if view !== element, view is UIScrollView, !(view is UITextView) { return view }
                at = view.superview
            } else {
                // Read by selector: SwiftUI's elements answer it undeclared.
                at = here.responds(to: NSSelectorFromString("accessibilityContainer"))
                    ? here.value(forKey: "accessibilityContainer") as? NSObject : nil
            }
        }
        return nil
    }

    /// Where a touch acts on a bar's button UIKit draws as a control of its
    /// own (`Evidence.touched`), read by hit testing; nil when the control is
    /// the app's own view. A disabled one takes no touch: it has the area it
    /// would take enabled, where the touch falls to a view it is in.
    private func touched(_ element: NSObject, drawn: CGRect) -> CGRect? {
        guard let control = element as? UIControl else { return nil }
        return Evidence.touched(drawn, in: window.bounds) { point in
            guard let hit = window.hitTest(point, with: nil) else { return false }
            return hit.isDescendant(of: control)
                || !control.isEnabled && control.isDescendant(of: hit) && control.point(inside: control.convert(point, from: window), with: nil)
        }
    }

    /// The columns UIKit draws over glass, each `sidebar` and an inspector,
    /// and what they draw themselves; nil when none is shown. UIKit draws the
    /// glass behind the column's own view, and a stock grouped Form's
    /// sections are left out, so what no view of the app's fills is clear.
    var glass: Glass? {
        let covered = self.covered()
        var columns = sidebars(besides: covered)
        if #available(iOS 26, *) { columns += self.columns(.inspector, besides: covered) }
        guard !columns.isEmpty else { return nil }
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = false
        let drawn = UIGraphicsImageRenderer(bounds: window.bounds, format: format).pngData { context in
            func render(_ view: UIView) {
                let origin = view.convert(view.bounds, to: window).origin
                context.cgContext.saveGState()
                context.cgContext.translateBy(x: origin.x, y: origin.y)
                view.layer.render(in: context.cgContext)
                context.cgContext.restoreGState()
            }
            for column in columns {
                let glass = Canvas.glassLayers(in: column.view.layer)
                glass.forEach { $0.isHidden = true }
                render(column.view)
                glass.forEach { $0.isHidden = false }
                for cell in Canvas.stockSections(under: column.view) {
                    context.cgContext.clear(cell.convert(cell.bounds, to: window))
                    render(cell.contentView)
                }
            }
        }
        return Glass(columns: columns.map(\.frame), drawn: drawn)
    }

    /// The layers in `layer` that draw UIKit's own glass: at regular width
    /// on an iPhone (iPhone Duo unfolded), a split view's column draws its
    /// glass in its own view, a visual effect's background under its
    /// content, where an iPad draws it behind the column (ADR 0079).
    private static func glassLayers(in layer: CALayer) -> [CALayer] {
        if let view = layer.delegate, NSStringFromClass(type(of: view)) == "_UIVisualEffectBackgroundView" { return [layer] }
        return (layer.sublayers ?? []).flatMap(glassLayers)
    }

    /// The cells under `view` UIKit fills as a stock grouped List's or
    /// Form's section: no view of the app's in their background, as SwiftUI
    /// puts a `listRowBackground`, and the system's section color. None UIKit
    /// keeps hidden: a row past the window's foot, where it last lay, over
    /// what is shown there.
    private static func stockSections(under view: UIView) -> [UICollectionViewListCell] {
        guard !view.isHidden else { return [] }
        if let cell = view as? UICollectionViewListCell {
            guard let fill = cell.backgroundConfiguration, fill.customView == nil else { return [] }
            // Their components, as UIKit gives one color in two color spaces.
            func rgba(_ color: UIColor) -> [CGFloat] {
                var (r, g, b, a): (CGFloat, CGFloat, CGFloat, CGFloat) = (0, 0, 0, 0)
                color.resolvedColor(with: cell.traitCollection).getRed(&r, green: &g, blue: &b, alpha: &a)
                return [r, g, b, a]
            }
            let (drawn, stock) = (rgba(fill.resolvedBackgroundColor(for: cell.tintColor)), rgba(.secondarySystemGroupedBackground))
            return zip(drawn, stock).allSatisfy { abs($0 - $1) < 1 / 255 } ? [cell] : []
        }
        return view.subviews.flatMap(stockSections)
    }

    /// The split views of the drawn view.
    private func splitViews() -> [UISplitViewController] {
        func all(_ controller: UIViewController) -> [UIViewController] {
            [controller] + controller.children.flatMap(all)
        }
        return all(container).compactMap { $0 as? UISplitViewController }
    }

    /// The primary column of each split view drawn beside its other
    /// columns, outside the layers `covered`: its view, and its frame in the
    /// window's points.
    private func sidebars(besides covered: [UIView]) -> [(view: UIView, frame: CGRect)] { columns(.primary, besides: covered) }

    /// The `column` of each split view as `sidebars` has the primary one.
    /// SwiftUI draws an inspector as a split view's; at compact width that
    /// view is collapsed and the inspector a sheet.
    private func columns(_ column: UISplitViewController.Column, besides covered: [UIView]) -> [(view: UIView, frame: CGRect)] {
        splitViews().compactMap { split in
            guard !split.isCollapsed, let view = split.viewController(for: column)?.view, view.window === window,
                  !view.isHidden, !covered.contains(where: view.isDescendant) else { return nil }
            return Evidence.column(view.convert(view.bounds, to: window), in: window.bounds).map { (view, $0) }
        }
    }

    /// Presses `element` as an assistive client would: the view's own
    /// action runs, or with none its list selects the row it is in, as a
    /// touch there does. False when neither took it.
    func press(_ element: NSObject) -> Bool {
        if element.accessibilityActivate() { return true }
        guard let control = element as? UIControl else { return select(rowOf: element) }
        control.sendActions(for: .touchUpInside)
        return true
    }

    /// Selects the list row `element` is drawn in through the list's
    /// delegate, which UIKit asks and tells of a touch; false in none a
    /// touch selects.
    private func select(rowOf element: NSObject) -> Bool {
        guard let list = ground(of: element) as? UICollectionView, let frame = frame(of: element),
              let row = list.indexPathForItem(at: list.convert(CGPoint(x: frame.midX, y: frame.midY), from: window)),
              list.allowsSelection, list.delegate?.collectionView?(list, shouldSelectItemAt: row) != false else { return false }
        list.selectItem(at: row, animated: false, scrollPosition: [])
        list.delegate?.collectionView?(list, didSelectItemAt: row)
        return true
    }

    /// The UIKit text input drawn at `element`, made first responder.
    func editor(for element: NSObject) -> FieldEditor? {
        guard let input = textInput(of: element, among: textInputs()) else { return nil }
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

    /// What the screen's scroll views leave out of the frame: never a text
    /// view's lines, a picker's wheel or a screen a sheet covers.
    var left: [Beyond.Left] {
        let covered = self.covered()
        return scrollViews { $0.isHidden || $0 is UITextView || $0 is UIDatePicker || $0 is UIPickerView || covered.contains($0) }.map { scroll in
            let inset = scroll.adjustedContentInset
            return Beyond.Left(shown: scroll.convert(scroll.bounds, to: window), above: scroll.contentOffset.y + inset.top,
                               below: scroll.contentSize.height + inset.bottom - scroll.contentOffset.y - scroll.bounds.height,
                               left: scroll.contentOffset.x + inset.left,
                               right: scroll.contentSize.width + inset.right - scroll.contentOffset.x - scroll.bounds.width)
        }
    }

    /// Every scroll view of the window: its content and the part shown.
    func scrollAreas() -> [ScrollArea] {
        scrollViews().map { scroll in
            ScrollArea(content: scroll.convert(CGRect(origin: .zero, size: scroll.contentSize), to: window),
                       shown: scroll.convert(scroll.bounds, to: window))
        }
    }

    /// The window's scroll views, none in a view `left` out.
    private func scrollViews(without left: (UIView) -> Bool = { _ in false }) -> [UIScrollView] {
        func all(_ view: UIView) -> [UIScrollView] {
            left(view) ? [] : ((view as? UIScrollView).map { [$0] } ?? []) + view.subviews.flatMap(all)
        }
        return all(window)
    }

    /// The text input `element` is, or the one drawn where it is, on its own
    /// `ground`: a field of the screen a sheet covers is no field of the
    /// sheet's, nor one scrolled out of a Form of what is drawn beside it.
    private func textInput(of element: NSObject, among fields: [(input: UIView, frame: CGRect)]) -> UIView? {
        if let input = (element as? UIView).flatMap(Canvas.textInput) { return input }
        guard let frame = frame(of: element) else { return nil }
        guard let ground = ground(of: element) else { return input(in: fields, at: frame) }
        return input(in: fields.filter { self.ground(of: $0.input) === ground }, at: frame)
    }

    /// `element`'s frame in the window's points.
    private func frame(of element: NSObject) -> CGRect? {
        if let view = element as? UIView, view.window === window { return view.convert(view.bounds, to: window) }
        let frame = element.accessibilityFrame
        guard !frame.isNull, !frame.isEmpty || frame.origin != .zero else { return nil }
        return window.convert(frame, from: window.screen.coordinateSpace)
    }

    /// Every text field and text view the window draws, with its frame: none
    /// in a hidden or clear view, as a cell a `List` keeps hidden over the
    /// rows it shows, its field's text in it (iOS 27.2).
    private func textInputs() -> [(input: UIView, frame: CGRect)] {
        func walk(_ view: UIView) -> [UIView] {
            if view.isHidden || view.alpha < 0.01 { return [] }
            return (Canvas.textInput(view).map { [$0] } ?? []) + view.subviews.flatMap(walk)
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

    /// The label an empty `input` shows its prompt in, a field's or a text
    /// view's, SwiftUI's or the app's own (iOS 27.2); nil once it holds text.
    private static func prompt(of input: UIView) -> UILabel? {
        guard ((input as? UITextField)?.text ?? (input as? UITextView)?.text ?? "").isEmpty else { return nil }
        return input.subviews.lazy.compactMap { $0 as? UILabel }.first { !$0.isHidden && $0.alpha > 0.01 && $0.text?.isEmpty == false }
    }

    /// Where `input` draws its `prompt`, in the window's points: beside the
    /// caret of a field being edited, the wider side of it, as the caret's
    /// color is none of the prompt's.
    private func promptFrame(_ prompt: UILabel, in input: UIView) -> CGRect {
        func caret(_ view: UIView) -> UIView? { view is any UITextCursorView ? view : view.subviews.lazy.compactMap(caret).first }
        let box = prompt.convert(prompt.bounds, to: window)
        guard let drawn = caret(input).map({ $0.convert($0.bounds, to: window).insetBy(dx: -1, dy: 0) }), drawn.intersects(box) else { return box }
        let before = box.divided(atDistance: drawn.minX - box.minX, from: .minXEdge).slice
        let after = box.divided(atDistance: box.maxX - drawn.maxX, from: .maxXEdge).slice
        return before.width > after.width ? before : after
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
        return LiveMap.own(children, of: element)
    }
}

extension HostRuntime {
    /// Whether the app runs in an iOS simulator.
    static var simulated: Bool {
        #if targetEnvironment(simulator)
        true
        #else
        false
        #endif
    }

    /// The hardware's model identifier: in a simulator, the device's it
    /// simulates (`iPhone18,3`), as its `hw.machine` is the Mac's `arm64`.
    static var model: String {
        ProcessInfo.processInfo.environment["SIMULATOR_MODEL_IDENTIFIER"] ?? Sysctl.string("hw.machine")
    }

    /// The device, or the Mac, the iOS host's app runs on, read from UIKit
    /// once its window scene is set.
    @MainActor static func measure() -> HostRuntime {
        let device = UIDevice.current
        let screen = Canvas.scene?.screen
        let idiom: String
        switch device.userInterfaceIdiom {
        case .phone: idiom = "phone"
        case .pad: idiom = "pad"
        case .mac: idiom = "mac"
        default: idiom = "\(device.userInterfaceIdiom.rawValue)"
        }
        return HostRuntime(
            pid: getpid(), system: "\(device.systemName) \(device.systemVersion)", model: model,
            iOSAppOnMac: ProcessInfo.processInfo.isiOSAppOnMac, simulator: simulated, idiom: idiom,
            screenScale: Double(screen?.scale ?? 0), screenWidth: Double(screen?.bounds.width ?? 0), screenHeight: Double(screen?.bounds.height ?? 0),
            textScales: Canvas.textScales
        )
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
