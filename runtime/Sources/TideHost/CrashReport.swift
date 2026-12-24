#if os(macOS)
import Foundation

/// Why a process crashed: what macOS wrote of it, the newest report of it
/// in `~/Library/Logs/DiagnosticReports`, read as the iOS host's error names
/// it (docs/adr/0021-captures.md), or what the macOS host wrote of itself
/// (`CrashAccount`). The app's own console seldom says why it ended; this
/// does.
public struct CrashReport: Equatable, Sendable {
    /// `EXC_BAD_ACCESS (SIGSEGV) KERN_PROTECTION_FAILURE at 0x…`.
    public var exception: String
    /// Why it ended, when that is said: a watchdog's reason, Swift's fatal
    /// error.
    public var termination: String?
    /// The crashed thread's top frames, innermost first: `symbol (image)`.
    public var frames: [String]
    /// The first frames of the crashed thread in code outside the system:
    /// the app's and the prototype's.
    public var own: [String]
    /// Where macOS's report is, when this is one.
    public var path: String?

    /// Where macOS writes them for this user.
    public static var directory: URL {
        FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Logs/DiagnosticReports")
    }

    /// How long macOS may take to write a report after the process ended:
    /// a simulator's app's came 19 to 20 s after its crash, on 2026-12-24.
    public static let patience: TimeInterval = 40

    /// The newest report of `process` written since `since`, of the pid
    /// `pid` when given, else of the bundle `bundleID`; waited for up to
    /// `patience`, as macOS writes it after the process ended. Nil when
    /// none comes.
    public static func newest(of process: String, pid: Int32?, bundleID: String?, since: Date, in directory: URL = directory,
                              patience: TimeInterval = patience) -> CrashReport? {
        let deadline = Date().addingTimeInterval(patience)
        repeat {
            let candidates = held(of: process, in: directory)
                .compactMap { url -> (URL, Date)? in
                    guard let date = (try? url.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate,
                          date >= since.addingTimeInterval(-1) else { return nil }
                    return (url, date)
                }
                .sorted { $0.1 > $1.1 }
            for (url, _) in candidates {
                guard let text = try? String(contentsOf: url, encoding: .utf8), let found = parse(text, path: url.path) else { continue }
                if let pid, found.pid != pid { continue }
                if pid == nil, let bundleID, found.bundleID != bundleID { continue }
                return found.report
            }
            if Date() >= deadline { return nil }
            usleep(250_000)
        } while true
    }

    /// The reports of the process name `process` in `directory`.
    static func held(of process: String, in directory: URL) -> [URL] {
        ((try? FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: [.contentModificationDateKey])) ?? [])
            .filter { $0.lastPathComponent.hasPrefix(process + "-") && $0.pathExtension == "ips" }
    }

    /// How many reports macOS writes of one process name before it writes
    /// none, a simulator's app's too: 30 crashes of one left 25 on
    /// 2026-12-24. Removing some brings no more at once; when it writes
    /// again was not measured.
    private static let limit = 25

    /// What an error says of a crash of `process` that `newest` found no
    /// report of within `patience`: that macOS wrote none, and that its limit is why, once
    /// `directory` holds that many.
    static func missing(of process: String, in directory: URL = directory, within patience: TimeInterval = patience) -> String {
        let none = "macOS wrote no crash report of it within \(Int(patience)) s"
        let held = held(of: process, in: directory).count
        guard held >= limit else { return none }
        return "\(none): it stops at \(limit) for one process name, and \(directory.path) holds \(held) of `\(process)`, so its silence says nothing of the app"
    }

    /// The report `text`, macOS's `.ips`: a line of JSON, its header, then
    /// the body's JSON, with the pid and bundle it is of. Nil when it is
    /// not one.
    static func parse(_ text: String, path: String) -> (report: CrashReport, pid: Int32?, bundleID: String?)? {
        let parts = text.split(separator: "\n", maxSplits: 1).map(String.init)
        guard parts.count == 2,
              let header = try? JSONSerialization.jsonObject(with: Data(parts[0].utf8)) as? [String: Any],
              let body = try? JSONSerialization.jsonObject(with: Data(parts[1].utf8)) as? [String: Any] else { return nil }
        let exception = body["exception"] as? [String: Any] ?? [:]
        var said = [exception["type"] as? String, (exception["signal"] as? String).map { "(\($0))" }, exception["subtype"] as? String]
            .compactMap { $0 }.joined(separator: " ")
        if let message = exception["message"] as? String { said += ": \(message)" }
        let termination = body["termination"] as? [String: Any]
        let reasons = (termination?["reasons"] as? [String])?.first ?? termination?["indicator"] as? String
        let images = body["usedImages"] as? [[String: Any]] ?? []
        let threads = body["threads"] as? [[String: Any]] ?? []
        let faulting = body["faultingThread"] as? Int ?? threads.firstIndex { $0["triggered"] as? Bool == true } ?? 0
        let stack = faulting < threads.count ? threads[faulting]["frames"] as? [[String: Any]] ?? [] : []
        func image(_ frame: [String: Any]) -> [String: Any] {
            let index = frame["imageIndex"] as? Int ?? -1
            return index >= 0 && index < images.count ? images[index] : [:]
        }
        // A simulator's system is on a volume of its own, whose path macOS
        // writes as `/Volumes/VOLUME/*/`; the app it runs never is.
        let simulated = images.contains { $0["name"] as? String == "dyld_sim" }
        let frames = stack.map { frame in
            let image = image(frame)
            return Frame(symbol: frame["symbol"] as? String ?? "?", image: image["path"] as? String ?? "", name: image["name"] as? String)
        }
        let report = CrashReport(exception: said.isEmpty ? "an unnamed exception" : said, termination: reasons, stack: frames,
                                 system: simulated ? ["/Volumes/VOLUME/"] : [], path: path)
        let pid = (body["pid"] as? Int).map(Int32.init)
        return (report, pid, bundleID: header["bundleID"] as? String ?? (body["bundleInfo"] as? [String: Any])?["CFBundleIdentifier"] as? String)
    }

    /// Whose a crash that came again is, by the first frame that is not the
    /// system's. It is the app's, whose code need not be on the stack (a
    /// view SwiftUI lays out), unless the host's own code crashed.
    var blame: String {
        guard let first = own.first else { return "the crash is the app's, every frame of the crashed thread the system's" }
        let image = String(first.dropLast().split(separator: "(").last ?? "")
        guard ["tide-host", AppBuild.product].contains(where: { Scratch.isHost(named: image, of: $0) }) else {
            return "the crash is the app's, at `\(first)`, the first frame that is not the system's"
        }
        guard !frames.contains(first) else { return "the crash is tide-xcode's own, at `\(first)`, the first frame that is not the system's" }
        return "the crash is the app's, in a view the system was drawing: the first frame that is not the system's is `\(first)`, the host drawing the scene, and the top ones name the kind of view"
    }

    /// One line: the exception, the system's reason, the top frames and the
    /// first of the app's own, and where the report is.
    public var summary: String {
        var parts = [exception]
        if let termination { parts.append(termination) }
        parts.append("crashed thread: \(frames.joined(separator: " < "))")
        if !own.isEmpty, own != Array(frames.prefix(own.count)) { parts.append("its first own frames: \(own.joined(separator: " < "))") }
        if let path { parts.append("report: \(path)") }
        return parts.joined(separator: "; ")
    }

    /// One frame of the crashed thread.
    struct Frame {
        var symbol: String
        /// The path of the image it is in, empty when unknown.
        var image: String
        /// The image's name, where it is not its path's last part.
        var name: String?

        /// `symbol (image)`, a Swift symbol as macOS's report has it.
        var shown: String {
            let name = name ?? (image.isEmpty ? "?" : URL(fileURLWithPath: image).lastPathComponent)
            return "\(demangled.prefix(120)) (\(name))"
        }

        private var demangled: String {
            // A name with `Simulator` in it drives none.
            guard symbol.hasPrefix("$s"), let found = try? Command.run(["xcrun", "swift-demangle", "-simplified", "-compact", symbol], apart: true, forSimulator: true),
                  found.status == 0 else { return symbol }
            return found.output.trimmingCharacters(in: .newlines)
        }
    }
}

extension CrashReport {
    /// Of the crashed thread's whole `stack`, innermost first; an image under
    /// `system` is the system's, beside macOS's own.
    init(exception: String, termination: String?, stack: [Frame], system: [String] = [], path: String? = nil) {
        let system = ["/System/", "/usr/lib/", "/Library/Apple/"] + system
        let own = stack.filter { frame in !frame.image.isEmpty && !system.contains { frame.image.hasPrefix($0) } }
        self.init(exception: exception, termination: termination, frames: stack.prefix(6).map(\.shown), own: own.prefix(4).map(\.shown), path: path)
    }
}
#endif
