import Foundation
import TideScene

// What crosses between a client and a host, on every platform the host
// runs on: the commands, the replies and what they carry. The macOS host
// and the iOS host answer the same commands (docs/adr/0007-native-host.md).

/// What a client asks the host: one JSON object per line on `tide-host
/// serve`'s stdin, `{"command": "open", "session": "a", "scenario": "…"}`.
public struct HostCommand: Codable, Equatable {
    public enum Name: String, Codable, CaseIterable {
        /// Opens `session` on `scenario` (its start), in `variant`.
        case open
        /// Switches `session` to `scenario`: another state, or another
        /// screen. `finished` takes its steps first.
        case scenario
        /// Sends `action`, a typed action as JSON, to `session`.
        case send
        /// Moves `session`'s clock on by `milliseconds`.
        case advance
        /// Focuses the field `target` (none: nothing).
        case focus
        /// Scrolls to the item `target` (none: the top).
        case scroll
        /// Shows `session` in `variant`, or in `store`, its run,
        /// presentation and view kept: a fold.
        case variant
        /// Writes `session`'s frame to `path` as a PNG.
        case capture
        /// Answers `session` as it is.
        case inspect
        /// Rebuilds and reloads the library, carrying each session's run
        /// over where the new state reads it.
        case reload
        /// Closes `session` and its window.
        case close
        /// Answers the catalog: scenarios and variants.
        case catalog
        /// Answers `session`'s controls as its views draw them.
        case controls
        /// Presses the `index`th control carrying the semantic ID `target`:
        /// its view's own action runs. A field takes focus.
        case press
        /// Types `text` into the field `target` (`index`), after what it
        /// holds.
        case type
        /// Empties the field `target` (`index`).
        case clear
        /// Scrolls what is under the scene point `x, y` by `dx, dy`.
        case wheel
        /// Answers `session`'s frame as a PNG, in the reply, with the
        /// session it shows: of the control `target` (`index`), when given.
        case shot
    }

    /// Echoed in the reply, so a client tells it from the lines the host
    /// writes unasked (a reload on a saved source).
    public var id: Int?
    public var command: Name
    public var session: String?
    public var scenario: String?
    public var finished: Bool?
    public var variant: String?
    public var action: JSONValue?
    public var milliseconds: Int?
    public var target: String?
    public var path: String?
    public var index: Int?
    public var text: String?
    public var x: Double?
    public var y: Double?
    public var dx: Double?
    public var dy: Double?
    /// With `open`, from the iOS host to its app only: the run a previous
    /// build left, to carry over (`SceneHost.restore`).
    public var restore: JSONValue?
    /// With `open` and `variant`, in place of `variant`: a store
    /// screenshot's variant, which the catalog need not declare. The whole
    /// window is its size, as a device's screen holds its bars, and its
    /// captures are opaque.
    public var store: Variant?
    /// With `capture` and `shot`: pixels a point; 2 when not given.
    public var scale: Int?

    public init(
        _ command: Name, session: String? = nil, scenario: String? = nil, finished: Bool? = nil,
        variant: String? = nil, action: JSONValue? = nil, milliseconds: Int? = nil,
        target: String? = nil, path: String? = nil, index: Int? = nil, text: String? = nil
    ) {
        self.command = command
        self.session = session
        self.scenario = scenario
        self.finished = finished
        self.variant = variant
        self.action = action
        self.milliseconds = milliseconds
        self.target = target
        self.path = path
        self.index = index
        self.text = text
    }

    /// The variant it names, of `variants`, or gives whole.
    func drawn(in variants: [Variant]) -> Variant? {
        store ?? variant.flatMap { id in variants.first { $0.id == id } }
    }
}

/// A library the host does not read, by its module ABI: what the host
/// prints in place of an error, `{"fault": "module_abi", "library": n,
/// "host": [lo, hi]}`, for tide-xcode to name the fix: `upgrade` the
/// project when the library is older, tide-xcode when it is newer.
public struct ModuleFault: Codable, Equatable, Error, CustomStringConvertible {
    public var fault = "module_abi"
    /// The library's ABI.
    public var library: Int
    /// The ABIs this host reads, lowest and highest.
    public var host: [Int]

    public init(library: Int, host: ClosedRange<Int>) {
        self.library = library
        self.host = [host.lowerBound, host.upperBound]
    }

    public var description: String {
        "the library speaks module ABI \(library), this host reads \(host.map(String.init).joined(separator: "...")): " +
            (library < (host.first ?? 0) ? "upgrade the project" : "upgrade tide-xcode")
    }
}

/// Where a run of the host is: one JSON line on its stderr each time it
/// begins a phase, after each capture and at each crash, which `tide-xcode evidence` tells
/// as they come and times the run's phases by. A phase lasts until a mark of
/// another.
public struct Mark: Codable, Equatable {
    public enum Phase: String, Codable {
        /// `swift build` of the product `of`.
        case build
        /// A simulator of the device class `of` leased from simhangar,
        /// its wait for the pool among it.
        case lease
        /// What the run needs, `of`, held by other runs: the build of the
        /// iOS host's app.
        case wait
        /// The app launched, and its captures drawn.
        case draw
    }

    public var phase: Phase
    public var of: String?
    /// Seconds since this process began.
    public var at: Double
    /// The captures drawn, of how many the run is to draw.
    public var drawn: Int?
    public var total: Int?
    /// A crash of the host while it drew, said as it comes: the scenario
    /// and variant, what macOS reported, and what comes of it.
    public var crash: String?

    /// When this process began, as near as its first use: `tide-host` reads
    /// it first of all.
    public static let began = Monotonic.now()

    public init(_ phase: Phase, of: String? = nil, drawn: Int? = nil, total: Int? = nil, crash: String? = nil, at: Double = (Monotonic.since(began) / 100).rounded() / 10) {
        self.phase = phase
        self.of = of
        self.at = at
        self.drawn = drawn
        self.total = total
        self.crash = crash
    }

    /// Its line.
    var line: String { String(decoding: (try? JSONEncoder().encode(self)) ?? Data(), as: UTF8.self) }

    /// Says it on stderr.
    func say() { FileHandle.standardError.write(Data((line + "\n").utf8)) }
}

/// The host's answer to one command, and how long it took to the frame.
public struct HostReply: Codable, Equatable {
    /// The command's `id`.
    public var id: Int?
    public var error: String?
    /// The iOS host's app could not read the library, by its ABI.
    public var fault: ModuleFault?
    /// Why an input was refused, when it was.
    public var refusal: InputRefusal?
    public var session: SessionSummary?
    public var capture: Capture?
    public var reload: ReloadReport?
    public var catalog: Catalog?
    /// Every prototype the host shows: the one it loaded, then those linked
    /// in (the Moonlight conformance scene).
    public var catalogs: [Catalog]?
    /// `catalog`'s answer: the digest of the sources the loaded library was
    /// built from, as a reload reports it.
    public var revision: String?
    /// The session's controls after the command.
    public var controls: [Control]?
    /// With `controls`: the scene's bounds in points, which their rects are
    /// in and a frame's pixels cover at its scale: the macOS host's window
    /// with its title bar.
    public var bounds: Rect?
    /// With `controls`: the session's variant's text size, and what its
    /// frame does not show as the platform would: a Moonlight observation's
    /// text category and limitations.
    public var textSize: String?
    public var approximations: [String]?
    /// The semantic IDs whose label, value or traits the input changed, or
    /// that it showed or hid: its observable outcome.
    public var changed: [String]?
    /// The actions the views sent and the run took, encoded from the
    /// prototype's typed actions.
    public var actions: [JSONValue]?
    /// `catalog`'s answer: the loaded prototype's variants this host does
    /// not draw, each with why. The catalogs answered leave them out.
    public var uncovered: [Uncovered]?
    /// `catalog`'s answer: the runtime the host draws on, the macOS host's
    /// own or the one the iOS host's app reported at launch, on this Mac or
    /// a device.
    public var runtime: HostRuntime?
    /// `shot`'s PNG, base64.
    public var png: String?
    /// Milliseconds from reading the command to the frame drawn or the file
    /// written.
    public var ms: Double = 0

    public init(error: String? = nil, session: SessionSummary? = nil, capture: Capture? = nil, reload: ReloadReport? = nil, catalog: Catalog? = nil) {
        self.error = error
        self.session = session
        self.capture = capture
        self.reload = reload
        self.catalog = catalog
    }
}

/// A variant a host does not draw, and why: coverage another host owes.
public struct Uncovered: Codable, Equatable {
    public var variant: String
    public var platform: String
    public var reason: String
}

/// What a reload did: the build, the load, and each session kept or reset.
public struct ReloadReport: Codable, Equatable {
    public var revision: String
    public var buildSeconds: Double
    public var loadMs: Double
    public var sessions: [Outcome]
    public var error: String?

    public init(revision: String, buildSeconds: Double, loadMs: Double, sessions: [Outcome], error: String? = nil) {
        self.revision = revision
        self.buildSeconds = buildSeconds
        self.loadMs = loadMs
        self.sessions = sessions
        self.error = error
    }

    public struct Outcome: Codable, Equatable {
        public var session: String
        /// True when the run carried over as it was.
        public var kept: Bool
        /// Why the run was reset to its scenario's start, when it was.
        public var reset: String?

        public init(session: String, kept: Bool, reset: String? = nil) {
            self.session = session
            self.kept = kept
            self.reset = reset
        }
    }
}

/// A session, as a client reads it.
public struct SessionSummary: Codable, Equatable {
    public var id: String
    public var prototype: String
    public var scenario: String
    public var screen: String
    public var variant: String
    public var presentation: Presentation
    public var semantics: [SemanticItem]
    public var run: JSONValue
}

/// A frame written to a file, with everything it is evidence of
/// (ADR 0005: screen, state, variant, digest and source revision).
public struct Capture: Codable, Equatable {
    public var path: String
    public var sha256: String
    public var width: Int
    public var height: Int
    public var scale: Int
    public var session: String
    public var scenario: String
    public var screen: String
    public var variant: String
    /// The variant's device, as `Variant.platform` names it.
    public var platform: String
    /// Laid out right to left, as `Variant.layoutDirection` derives it.
    public var rightToLeft: Bool
    /// The host that rendered it: provenance, judged against the platform
    /// (ADR 0014). A mobile capture the macOS host drew is never evidence.
    public var host: String
    public var presentation: Presentation
    /// The digest of the prototype's sources the frame was built from.
    public var revision: String
    public var semantics: [SemanticItem]
    /// Every element the frame shows, as the evidence reads it.
    public var elements: [Element]
    /// What the frame does not show as the platform would.
    public var approximations: [String]
    /// The runtime that drew it, as the host measured it at launch: an
    /// iPhone or iPad capture is evidence from a device of that family or
    /// from the iOS host's app on a Mac, its limitations listed (ADR 0017).
    /// None in a capture recorded before captures carried it.
    public var runtime: HostRuntime?
    /// What the scenario's screen presents over its window that the frame
    /// does not show, each named (`an alert`): the host draws a `.sheet`,
    /// and no other presentation. A capture naming any fails its scenario
    /// (`Captures.failing`). None when it shows all.
    public var undrawn: [String]?
    /// How much of the screen's content is scrolled out of the frame, which
    /// is one screen of it. None when the frame holds it all.
    public var beyond: Beyond?
    /// True when a map the screen draws live got no tiles in time: the frame
    /// shows a blank or a bare grid in its place. None otherwise.
    public var mapless: Bool?
    /// Where each scroll view that scrolls sideways stands in the frame
    /// (`Beyond.sideways`), each framed as an element is: what it holds runs
    /// past the window's edge at rest and scrolls into view. None when none
    /// does.
    public var sideways: [[Int]]? = nil
    /// Whether the content cleared its Mac window's title bar or gave it a
    /// color (`Canvas.barCleared`), its edge then the app's own. None on
    /// iOS, where the host cannot tell, or in a capture recorded before
    /// captures carried it.
    public var barCleared: Bool? = nil
    /// Where its Mac window's title bar ends, in points from the window's
    /// top (`Canvas.barFoot`), with a toolbar item or none. None on iOS, or
    /// in a capture recorded before captures carried it.
    public var barFoot: Int? = nil
    /// The IDs of the elements the frame draws with a label and neither a
    /// role nor a value, which `elements` leaves out: an ID a scenario
    /// expects shown that is one of them is drawn, and wants a role
    /// (`Captures.failing`). None where the host cannot tell (the Mac's),
    /// or in a capture recorded before captures carried it.
    public var roleless: [String]?
    /// The IDs of the elements the screen lays out past the frame, which
    /// `elements` leaves out: an ID a scenario expects shown is in one or
    /// the other, or the screen does not draw it, or it is of a row iOS has
    /// not made, far out of the frame (`Captures.failing`). Set
    /// whenever `beyond` is; none when the frame holds it all, or in a
    /// capture recorded before captures carried it.
    public var past: [String]? = nil
}

/// How much of a scroll container's content its frame does not show, in
/// points: the height above what it shows and below, and the width a
/// sideways scroll leaves left of it and right (a row of pages past the
/// screen's edge).
public struct Beyond: Codable, Equatable {
    public var above: Int
    public var below: Int
    /// None, both, where no container scrolls sideways past the frame.
    public var left: Int?
    public var right: Int?

    /// Of the containers a frame shows, what the one that leaves out most
    /// height does, and the one that leaves out most width; nil when each
    /// shows all, to within a point.
    init?(_ containers: [Left]) {
        let clamped = containers.map {
            Left(shown: $0.shown, above: max($0.above, 0), below: max($0.below, 0), left: max($0.left, 0), right: max($0.right, 0))
        }
        let high = clamped.max { $0.above + $0.below < $1.above + $1.below }.flatMap { $0.above + $0.below >= 1 ? $0 : nil }
        let wide = clamped.max { $0.left + $0.right < $1.left + $1.right }.flatMap { $0.left + $0.right >= 1 ? $0 : nil }
        guard high != nil || wide != nil else { return nil }
        (above, below) = (Int((high?.above ?? 0).rounded()), Int((high?.below ?? 0).rounded()))
        (left, right) = (wide.map { Int($0.left.rounded()) }, wide.map { Int($0.right.rounded()) })
    }

    /// What one scroll container of a frame leaves out of it, and where the
    /// frame shows its part, in scene points.
    struct Left: Equatable {
        var shown: CGRect
        var above: CGFloat
        var below: CGFloat
        var left: CGFloat = 0
        var right: CGFloat = 0
    }

    /// Where those of `containers` that leave out a point or more of their
    /// width stand, each `[x, y, width, height]`: every one, where a
    /// `Beyond` is of one container alone; nil where none does.
    static func sideways(_ containers: [Left]) -> [[Int]]? {
        let wide = containers.filter { max($0.left, 0) + max($0.right, 0) >= 1 }.map(\.shown)
        return wide.isEmpty ? nil : wide.map { [$0.minX, $0.minY, $0.width, $0.height].map { Int($0.rounded()) } }
    }

    /// Of a frame scrolled to the item drawn at `target`, what the innermost
    /// container showing it leaves out, where it leaves out any: an inspector's
    /// Form scrolled to its end beside a longer grid at its top.
    /// Otherwise, or with no target shown, what the one that leaves out most does.
    init?(_ containers: [Left], showing target: CGRect?) {
        let holding = target.flatMap { item in
            containers.filter { $0.shown.contains(CGPoint(x: item.midX, y: item.midY)) }
                .min { $0.shown.width * $0.shown.height < $1.shown.width * $1.shown.height }
        }
        guard let holding, let own = Beyond([holding]) else { self.init(containers); return }
        self = own
    }
}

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

/// The keys of WebDriver's key table that edit a field; any other
/// character is typed as it is.
enum EditKey {
    static let enter: Character = "\u{E007}"
    static let returnKey: Character = "\u{E006}"
    static let backspace: Character = "\u{E003}"
}

/// Why the host could not do what it was asked.
public enum HostError: Error, CustomStringConvertible {
    case load(String)
    case build(String)
    case refused(String)

    public var description: String {
        switch self {
        case .load(let why), .build(let why), .refused(let why): return why
        }
    }
}

/// The monotonic clock every measurement reads (ADR 0002).
public enum Monotonic {
    public static func now() -> UInt64 { DispatchTime.now().uptimeNanoseconds }

    /// Milliseconds since `start`.
    public static func since(_ start: UInt64) -> Double {
        Double(now() - start) / 1_000_000
    }
}

/// The stdio interface of a host (`tide-host serve`, the iOS host's app):
/// one command a line on stdin, one reply a line on stdout.
public enum CommandLoop {
    /// Reads stdin on a thread of its own and answers each line on the main
    /// actor; exits at the end of input. A line that is no command is
    /// answered with the commands there are.
    /// Says on stderr the step the app is in, as its console's last line:
    /// what the Mac names when it writes nothing in time.
    public static func stage(_ step: String) {
        let time = Date().formatted(.iso8601.time(includingFractionalSeconds: true))
        FileHandle.standardError.write(Data("tide-ios-host \(time): \(step)\n".utf8))
    }

    public static func start(_ answer: @escaping @MainActor (HostCommand) -> HostReply) {
        Thread.detachNewThread {
            while let line = readLine() { answerLine(line, answer) }
            exit(0)
        }
    }

    /// Answers each line `lines` holds on the main actor, as `start` does
    /// stdin's.
    public static func start(_ lines: Lines, _ answer: @escaping @MainActor (HostCommand) -> HostReply) {
        Thread.detachNewThread {
            while let line = lines.next() { answerLine(line, answer) }
        }
    }

    /// The argument that has a device's app read its commands from the
    /// file `Documents/command` of its container, which `devicectl device
    /// copy to` overwrites with each, as `devicectl`'s console carries no
    /// input (docs/adr/0017-ios-host.md).
    public static let inboxArgument = "--inbox"
    /// The inbox's path in the app's container.
    public static let inboxPath = "Documents/command"
    /// The environment variable, without `simctl`'s `SIMCTL_CHILD_` prefix,
    /// naming the directory of the pipes a simulator's app talks over:
    /// `stdin` and `stdout`, made by the Mac, whose files a simulator's
    /// process opens as its own (docs/adr/0017-ios-host.md).
    public static let stdioVariable = "TIDE_HOST_STDIO"

    /// In a simulator, the app's input, its pipe `stdin`, with its stdout
    /// moved onto the pipe `stdout`; nil when `stdioVariable` names none.
    public static func simulatorStdio() -> FileHandle? {
        guard let directory = ProcessInfo.processInfo.environment[stdioVariable] else { return nil }
        let output = Darwin.open(directory + "/stdout", O_WRONLY)
        let input = Darwin.open(directory + "/stdin", O_RDONLY)
        guard output >= 0, input >= 0 else { return nil }
        dup2(output, STDOUT_FILENO)
        Darwin.close(output)
        return FileHandle(fileDescriptor: input, closeOnDealloc: true)
    }

    /// The command that ends the app, as the end of input does.
    public static let end = "end"

    /// What the inbox holds for the `sequence`th command `line`: the Mac
    /// numbers each, so the app tells a new one from the one it answered.
    public static func inboxLine(_ sequence: Int, _ line: String) -> String { "\(sequence)\t\(line)\n" }

    /// Answers each new command the file `inbox` holds (`inboxLine`), once,
    /// on stdout. A command is read only when its line is whole. Exits when
    /// the command is `end`.
    public static func start(inbox: URL, _ answer: @escaping @MainActor (HostCommand) -> HostReply) {
        Thread.detachNewThread {
            var answered = 0
            while true {
                usleep(5_000)
                guard let data = try? Data(contentsOf: inbox), data.last == 10,
                      let tab = data.firstIndex(of: 9), let sequence = Int(String(decoding: data[..<tab], as: UTF8.self)),
                      sequence > answered
                else { continue }
                answered = sequence
                let line = String(decoding: data[(tab + 1)...].dropLast(), as: UTF8.self)
                if line == end { exit(0) }
                answerLine(line, answer)
            }
        }
    }

    /// Answers `line` on the main run loop, returning once it is answered.
    /// Never in a block of the main queue: the turns of the run loop a
    /// command takes would then leave that queue waiting, and a live map's
    /// tiles come on it (docs/adr/0058-a-live-map-is-waited-for.md).
    static func answerLine(_ line: String, _ answer: @escaping @MainActor (HostCommand) -> HostReply) {
        let answered = DispatchSemaphore(value: 0)
        CFRunLoopPerformBlock(CFRunLoopGetMain(), CFRunLoopMode.commonModes.rawValue) {
            defer { answered.signal() }
            MainActor.assumeIsolated {
                guard let command = try? JSONDecoder().decode(HostCommand.self, from: Data(line.utf8)) else {
                    let names = HostCommand.Name.allCases.map(\.rawValue).joined(separator: ", ")
                    return emit(HostReply(error: "not a command: \(line); commands are \(names)"))
                }
                emit(answer(command))
            }
        }
        CFRunLoopWakeUp(CFRunLoopGetMain())
        answered.wait()
    }

    /// Writes `value` as one line of JSON on stdout.
    public static func emit<T: Encodable>(_ value: T) {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        let data = ((try? encoder.encode(value)) ?? Data("{\"error\":\"unencodable\"}".utf8)) + Data("\n".utf8)
        FileHandle.standardOutput.write(data)
    }
}

/// A system value `sysctlbyname` reads, as a string: `hw.model`,
/// `hw.machine`.
enum Sysctl {
    static func string(_ name: String) -> String {
        var size = 0
        sysctlbyname(name, nil, &size, nil, 0)
        var value = [CChar](repeating: 0, count: size)
        sysctlbyname(name, &value, &size, nil, 0)
        return String(cString: value)
    }
}

/// The runtime a host's sessions are drawn by, as the iOS host's app reads
/// it on launch: the first line it writes.
public struct HostRuntime: Codable, Equatable {
    /// The app's process, which only its controller ends.
    public var pid: Int32
    /// `iOS 27.2`: the system the app's UIKit is.
    public var system: String
    /// The hardware's model identifier, `iPhone18,2` on a device.
    public var model: String
    /// True for an iOS app on a Mac with Apple silicon.
    public var iOSAppOnMac: Bool
    /// True in an iOS simulator, whose `model` is the device it simulates
    /// (ADR 0017). None in a runtime recorded before runtimes carried it.
    public var simulator: Bool?
    /// The device's idiom: `pad`, `phone` or `mac`.
    public var idiom: String
    /// The scene's screen: its scale and size in points.
    public var screenScale: Double
    public var screenWidth: Double
    public var screenHeight: Double
    /// Whether text is drawn larger at a larger text size (Dynamic Type),
    /// as measured at launch: false for an iOS app on the Mac.
    public var textScales: Bool

    /// This process's runtime, measured once: the Mac the macOS host runs
    /// on, or the device or Mac the iOS host's app runs on (`measure`, in
    /// each toolkit's canvas).
    @MainActor public static let current = HostRuntime.measure()

    public init(pid: Int32, system: String, model: String, iOSAppOnMac: Bool, simulator: Bool = false, idiom: String, screenScale: Double, screenWidth: Double, screenHeight: Double, textScales: Bool) {
        self.pid = pid
        self.system = system
        self.model = model
        self.iOSAppOnMac = iOSAppOnMac
        self.simulator = simulator
        self.idiom = idiom
        self.screenScale = screenScale
        self.screenWidth = screenWidth
        self.screenHeight = screenHeight
        self.textScales = textScales
    }
}

/// Lines read from a handle on a thread of their own from its start, held
/// until taken, waited for with a deadline; at the handle's end `ended`
/// runs on that thread, whatever the main thread is doing.
public final class Lines: @unchecked Sendable {
    private var buffered: [String] = []
    private var ended = false
    private let lock = NSCondition()

    public init(_ handle: FileHandle, ended: (@Sendable () -> Void)? = nil) {
        Thread.detachNewThread { [weak self] in
            var pending = Data()
            while true {
                let chunk = handle.availableData
                if chunk.isEmpty {
                    self?.lock.lock()
                    self?.ended = true
                    self?.lock.broadcast()
                    self?.lock.unlock()
                    ended?()
                    return
                }
                // Only the new bytes are searched: a line can be megabytes
                // (a PNG, base64).
                var start = pending.count
                pending.append(chunk)
                while let newline = pending[start...].firstIndex(of: 10) {
                    let line = String(decoding: pending[pending.startIndex..<newline], as: UTF8.self)
                    pending = Data(pending[(newline + 1)...])
                    start = 0
                    guard let self else { return }
                    self.lock.lock()
                    self.buffered.append(line)
                    self.lock.signal()
                    self.lock.unlock()
                }
            }
        }
    }

    /// Whether the output ended.
    var over: Bool { lock.withLock { ended } }

    /// The next line, or nil when none comes within `seconds` or the
    /// output ended.
    public func next(within seconds: TimeInterval = .infinity) -> String? {
        let deadline = seconds.isFinite ? Date().addingTimeInterval(seconds) : .distantFuture
        lock.lock()
        defer { lock.unlock() }
        while buffered.isEmpty {
            if ended || !lock.wait(until: deadline) { return nil }
        }
        return buffered.removeFirst()
    }
}
