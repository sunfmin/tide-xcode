import CryptoKit
import Foundation
import TideScene

/// One client's view of the prototype: its own run, presentation, variant
/// and window. Nothing is shared between sessions but the loaded library,
/// so closing one leaves the others as they were. Its `Canvas` draws it in
/// the platform's toolkit: an AppKit window on the macOS host, a UIKit
/// window in the iOS host's app.
@MainActor
public final class Session {
    public let id: String
    /// The prototype whose library draws it.
    public let prototype: String
    public private(set) var scenario: String
    public private(set) var run: JSONValue
    public private(set) var screen: String
    public private(set) var semantics: [SemanticItem]
    public private(set) var presentation = Presentation()
    public private(set) var variant: Variant
    /// The target the drawn view was last scrolled to.
    private var scrolled: String?
    let canvas: Canvas
    /// A store screenshot's session: the whole window the variant's size,
    /// its captures opaque.
    let whole: Bool

    /// The platform this host renders, and it alone (ADR 0016).
    public static let host = HostPlatform.here

    /// `whole`: the whole window, its bars among it, is the variant's size,
    /// as a device's screen holds its bars (a store screenshot's).
    init(id: String, prototype: String, scenario: String, variant: Variant, reply: ModuleReply, whole: Bool = false) throws {
        try Session.admit(variant)
        self.id = id
        self.prototype = prototype
        self.scenario = scenario
        self.variant = variant
        (run, screen, semantics) = try Session.read(reply)
        self.whole = whole
        canvas = Canvas(variant, whole: whole)
    }

    /// Takes the prototype's reply as this session's run.
    func take(_ reply: ModuleReply, scenario: String? = nil) throws {
        (run, screen, semantics) = try Session.read(reply)
        if let scenario { self.scenario = scenario }
    }

    func present(_ presentation: Presentation) { self.presentation = presentation }

    /// Refuses a variant this host may not draw: no session is ever in one.
    static func admit(_ variant: Variant) throws {
        if let why = variant.refusal(on: host) { throw HostError.refused(why) }
    }

    func show(_ variant: Variant) throws {
        try Session.admit(variant)
        self.variant = variant
        canvas.show(variant)
    }

    /// Draws the run with `module`, until the frame is complete. A new
    /// library draws into a new view: `fresh` after a reload. A list
    /// scrolls by the heights it estimates for rows not laid out, and stops
    /// short at a large text size: a newly given target is scrolled to again,
    /// its rows laid out, until that moves nothing.
    func draw(_ module: LoadedModule, fresh: Bool = false) throws {
        func draw(_ shown: Presentation, fresh: Bool = false) throws {
            try canvas.draw(module, RenderRequest(run: run, presentation: shown, variant: variant), fresh: fresh, of: scenario)
        }
        try draw(presentation, fresh: fresh)
        defer { scrolled = presentation.scroll }
        guard presentation.scroll != nil, fresh || presentation.scroll != scrolled else { return }
        _ = settledControls()
        for _ in 0..<5 {
            let before = canvas.left
            // The view follows a change of target alone.
            try draw(Presentation(focus: presentation.focus))
            try draw(presentation)
            _ = settledControls()
            if canvas.left == before { break }
        }
    }

    /// The window as drawn, or the part of it `rect` (scene points) covers,
    /// as a PNG at `scale` pixels a point, in memory: a frame is written
    /// nowhere unless a capture asks (ADR 0004). A store screenshot's is
    /// opaque, on the window's background and without an alpha channel, as
    /// App Store Connect takes it.
    func png(_ rect: Rect? = nil, scale: Int = 2) throws -> (png: Data, width: Int, height: Int) {
        try canvas.png(rect, scale: scale, opaque: whole)
    }

    /// The window as drawn, as a PNG at `scale`, opaque as `png` draws it
    /// when the session is a store screenshot's, with the capture it is
    /// when written to `path`.
    /// Refused unless the frame is the variant's width (and, opaque, its
    /// height) times `scale` and drawn in its appearance.
    func capture(as path: URL, revision: String, scale: Int = 2) throws -> (capture: Capture, png: Data) {
        try Session.admit(variant)
        let mapless = canvas.settleMaps()
        let moment = try settled(scale: scale)
        let found = moment.found
        let (png, width, height) = (try moment.picture.png(), moment.picture.width, moment.picture.height)
        // Of a frame scrolled to an item, what the container showing it leaves out.
        let target = presentation.scroll.flatMap { scroll in found.first { $0.id == scroll }?.frame }
        let left = canvas.left
        let beyond = Beyond(left, showing: target)
        let (wide, high) = (Int(variant.width) * scale, Int(variant.height) * scale)
        guard width == wide, whole ? height == high : height >= high else {
            throw HostError.refused("the frame of \(scenario) is \(width)x\(height) pixels, not \(variant.id)'s \(wide)x\(high) at \(scale)x: nothing is cropped or scaled into a variant")
        }
        guard canvas.dark == variant.dark else {
            throw HostError.refused("the frame of \(scenario) was drawn \(canvas.dark ? "dark" : "light"), not as \(variant.id) asks")
        }
        let undrawn = canvas.undrawn
        let capture = Capture(
            path: path.path,
            sha256: SHA256.hash(data: png).map { String(format: "%02x", $0) }.joined(),
            width: width, height: height, scale: scale,
            session: id, scenario: scenario, screen: screen, variant: variant.id,
            platform: variant.platform, rightToLeft: variant.layoutDirection == .rightToLeft, host: Session.host.rawValue,
            presentation: presentation, revision: revision, semantics: semantics,
            elements: Evidence.elements(found, png: png, scale: scale, window: canvas.size, glass: canvas.glass, drawings: canvas.drawings),
            approximations: Canvas.approximations(of: variant) + (mapless ? ["a live map is drawn without its tiles, a blank or a bare grid: none came within \(Int(LiveMap.bound)) s"] : []), runtime: .current,
            undrawn: undrawn.isEmpty ? nil : undrawn, beyond: beyond, mapless: mapless ? true : nil,
            sideways: Beyond.sideways(left), barCleared: canvas.barCleared, barFoot: canvas.barFoot, roleless: canvas.roleless, past: beyond.map { _ in Evidence.past(found, window: canvas.size) }
        )
        return (capture, png)
    }

    /// The longest a capture waits for its screen to rest, in seconds: one
    /// that never does, as with a spinner, is captured then as it is.
    static let settleBound: TimeInterval = 1

    /// The window's elements and its picture, of one settled moment: taken
    /// again until two pictures `Still.held` apart, and the elements'
    /// frames read before each, are the same, for at most `settleBound`.
    /// Words may still be on their way to their frames, by an animation of
    /// the app's or a layout under way, when a screen is first drawn.
    private func settled(scale: Int) throws -> Moment {
        try Still.wait(within: Self.settleBound, still: Still.held, busy: { false }, shown: {
            // Read before the frame is drawn: the first reading of a window's
            // elements changes what it draws, a selected row's fill on iOS and
            // a toolbar's symbol on the Mac, and a live session has read them.
            let found = canvas.found()
            return Moment(found: found, picture: try canvas.drawn(scale: scale, opaque: whole))
        }, turn: {
            RunLoop.main.run(until: Date().addingTimeInterval(Still.held))
            canvas.turn()
        }).shown
    }

    /// Elements and a picture taken together: the same as another's when the
    /// pictures and the elements' frames are.
    private struct Moment: Equatable {
        let found: [Found]
        let picture: Picture

        static func == (one: Moment, other: Moment) -> Bool {
            one.picture == other.picture && one.found.map(\.frame) == other.found.map(\.frame)
        }
    }

    /// Writes `png` to `path`, its directory made first.
    static func write(_ png: Data, to path: URL) throws {
        try FileManager.default.createDirectory(at: path.deletingLastPathComponent(), withIntermediateDirectories: true)
        try png.write(to: path, options: .atomic)
    }

    func close() { canvas.close() }

    /// The scene's bounds in points: what a frame of it covers.
    var bounds: Rect {
        Rect(x: 0, y: 0, width: Int(canvas.size.width.rounded()), height: Int(canvas.size.height.rounded()))
    }

    /// What a client sees of the session.
    public var summary: SessionSummary {
        SessionSummary(id: id, prototype: prototype, scenario: scenario, screen: screen, variant: variant.id, presentation: presentation, semantics: semantics, run: run)
    }

    private static func read(_ reply: ModuleReply) throws -> (JSONValue, String, [SemanticItem]) {
        if let error = reply.error { throw HostError.refused(error) }
        guard let run = reply.run, let screen = reply.screen else { throw HostError.refused("the library answered no run") }
        return (run, screen, reply.semantics ?? [])
    }
}

/// A scroll container of a canvas, in the scene's points: the frame of all
/// its content, and the part of it shown.
struct ScrollArea {
    var content: CGRect
    var shown: CGRect
}

extension CGRect {
    /// Whether `other` is this rect, to within half a point.
    func same(_ other: CGRect) -> Bool {
        abs(minX - other.minX) < 0.5 && abs(minY - other.minY) < 0.5 && abs(width - other.width) < 0.5 && abs(height - other.height) < 0.5
    }
}

/// What a canvas reads of an element carrying an identifier, in its
/// toolkit's terms made common: `Session.located` makes the control of it.
struct Reading {
    var id: String
    var element: NSObject
    var button = false
    var field = false
    var secure = false
    var disabled = false
    var selected = false
    /// The label given, when one is.
    var label: String?
    /// The value shown: a field's text.
    var shown: String?
    /// In the scene's points from its top left; nil when not laid out.
    var frame: CGRect?
}

extension Session {
    /// The controls the session's window shows, in reading order, then those
    /// the prototype declares that no element draws (scrolled away, or drawn
    /// by the platform, such as a navigation title): the latter `offscreen`.
    /// An identifier the prototype does not declare (the toolkit names some
    /// of its own) is no control.
    func controls() -> [Control] {
        let drawn = located()
        return drawn.map(\.control) + offscreen(drawn.map(\.control.id))
    }

    /// The controls once the window has settled: read after each turn of
    /// the run loop until two readings in a row agree with the one before
    /// them, for at most a second. An input answers these, so what it
    /// changed is in its reply and an inspection after it reads the same.
    func settledControls() -> [Control] {
        var last = controls()
        var agreeing = 0
        let deadline = Date().addingTimeInterval(1)
        while agreeing < 2, Date() < deadline {
            canvas.turn()
            let now = controls()
            agreeing = now == last ? agreeing + 1 : 0
            last = now
        }
        return last
    }

    /// Each drawn control with the element it was read from: a control
    /// that shows nothing of itself, its frame missing the scene or, inside
    /// a scroll container, the part of the container shown, is `offscreen`;
    /// one drawn where a scroll container's shown part is is `scrollable`.
    /// A secure field's value is never answered.
    func located() -> [(control: Control, element: NSObject)] {
        let declared = Dictionary(semantics.map { ($0.id, $0.role) }, uniquingKeysWith: { first, _ in first })
        let scene = CGRect(origin: .zero, size: canvas.size)
        let areas = canvas.scrollAreas()
        return canvas.readings().compactMap { read in
            guard let role = declared[read.id] else { return nil }
            let scrollable: Bool = read.frame.map { frame in areas.contains { $0.shown.same(frame) } } ?? false
            let hidden: Bool = read.frame.map { !Session.shows($0, scene: scene, areas: areas) } ?? true
            let traits: [String] = [
                (read.button, "button"), (read.field, "textField"), (read.secure, "secure"), (read.disabled, "disabled"),
                (read.selected, "selected"), (role == "row", "row"), (presentation.focus == read.id, "focused"),
                (scrollable, "scrollable"), (hidden, "offscreen"),
            ].filter(\.0).map(\.1)
            let rect = read.frame.map {
                Rect(x: Int($0.minX.rounded()), y: Int($0.minY.rounded()), width: Int($0.width.rounded()), height: Int($0.height.rounded()))
            } ?? .none
            let control = Control(
                id: read.id, role: role, label: read.label ?? (read.field ? "" : read.shown ?? ""),
                value: read.secure ? nil : (read.field || read.label != nil ? read.shown : nil), traits: traits, rect: rect
            )
            return (control, read.element)
        }
    }

    /// Whether a control drawn at `frame` shows some of itself: within the
    /// scene and the shown part of every scroll container whose content
    /// holds it.
    static func shows(_ frame: CGRect, scene: CGRect, areas: [ScrollArea]) -> Bool {
        let centre = CGPoint(x: frame.midX, y: frame.midY)
        let shown = areas.filter { $0.content.contains(centre) }.reduce(scene) { $0.intersection($1.shown) }
        let seen = frame.intersection(shown)
        return !seen.isNull && seen.width > 0 && seen.height > 0
    }

    /// The declared items no element of the window carries.
    private func offscreen(_ ids: [String]) -> [Control] {
        let drawn = Set(ids)
        return semantics.filter { !drawn.contains($0.id) }.map { item in
            Control(id: item.id, role: item.role, label: item.label, value: nil,
                    traits: (item.role == "row" ? ["row"] : []) + ["offscreen"], rect: .none)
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
        guard canvas.press(element) else {
            throw InputError(refusal: .notInteractable, description: "\(id) took no press: it has no action of its own, and no list selects its row")
        }
        // An iOS list tells its selection's binding two turns after its
        // delegate (iOS 27.2).
        return try applySent(module, within: 10)
    }

    /// Types `text` into the field, after what it holds or in its place
    /// (`replace`), through the toolkit's own text editing: the view's
    /// binding sends each edit as it would for the user. The field takes
    /// focus. Answers the actions applied.
    func type(_ id: String, index: Int, text: String, replace: Bool, module: LoadedModule) throws -> [JSONValue] {
        let (control, element) = try element(id, index: index, module: module)
        guard control.traits.contains("textField"), !control.traits.contains("disabled") else {
            throw InputError(refusal: .notInteractable, description: "\(id) takes no text")
        }
        // The field takes focus and is drawn focused before its editor is
        // taken: a view that follows focus, made first responder by the
        // draw after the first edit, would select what was typed so far
        // and the next character would replace it.
        _ = try module.ask(ModuleRequest(.sent))
        present(Presentation(focus: id, scroll: presentation.scroll))
        try draw(module)
        guard let editor = canvas.editor(for: element) else {
            throw InputError(refusal: .notInteractable, description: "\(id) has no editable field")
        }
        var applied: [JSONValue] = []
        // Each edit is taken and drawn before the next: a view drawn from
        // the run's old text would write it back into the field.
        func edit(_ change: () -> Void) throws {
            change()
            applied += try applySent(module)
        }
        editor.select(all: replace)
        if replace { try edit { editor.insert("") } }
        for character in text {
            switch character {
            case EditKey.enter, EditKey.returnKey: try edit { editor.newline() }
            case EditKey.backspace: try edit { editor.backspace() }
            default: try edit { editor.insert(String(character)) }
            }
        }
        return applied
    }

    /// Scrolls the scroll view under the scene point `x, y` by `dx, dy`
    /// points, as a wheel would, without an event.
    func wheel(x: Double, y: Double, dx: Double, dy: Double, module: LoadedModule) throws {
        guard canvas.scroll(x: x, y: y, dx: dx, dy: dy) else {
            throw InputError(refusal: .missingTarget, description: "nothing scrolls at \(Int(x)),\(Int(y))")
        }
        try draw(module)
    }

    /// Applies each action the views sent, in order, then draws. With none
    /// sent yet, gives them up to `turns` of the run loop to send one,
    /// undrawn: the run's old state would take back what they show.
    private func applySent(_ module: LoadedModule, within turns: Int = 0) throws -> [JSONValue] {
        var actions = try module.ask(ModuleRequest(.sent)).actions ?? []
        for _ in 0..<turns where actions.isEmpty {
            canvas.turn()
            actions = try module.ask(ModuleRequest(.sent)).actions ?? []
        }
        for action in actions {
            try take(try module.ask(ModuleRequest(.send, run: run, action: action)))
        }
        try draw(module)
        return actions
    }
}
