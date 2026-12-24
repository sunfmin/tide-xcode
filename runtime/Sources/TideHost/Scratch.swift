#if os(macOS)
import Foundation

/// A tide-host's scratch directory, `tide-hosts-<user>/<its pid>`; whoever
/// uses it makes it. It is in `TMPDIR`, which Foundation's temporary
/// directory does not follow: `MacHost` has that of the `draw` it ends in
/// its own.
public enum Scratch {
    /// The hosts' directories and nothing else, as the temporary directory
    /// may hold a million entries, too many to list at each start.
    private static let hosts = (ProcessInfo.processInfo.environment["TMPDIR"].map { URL(fileURLWithPath: $0) } ?? FileManager.default.temporaryDirectory)
        .appendingPathComponent("tide-hosts-\(getuid())")

    /// This process's.
    public static let directory = hosts.appendingPathComponent("\(getpid())")

    /// Removes this process's directory when it exits, and now, beside its
    /// work, each one whose maker has ended, as SIGKILL leaves its own: its
    /// pid runs no tide-host, though a daemon may have it since.
    public static func removeOnExit() {
        atexit { try? FileManager.default.removeItem(at: Scratch.directory) }
        DispatchQueue.global(qos: .utility).async {
            for name in (try? FileManager.default.contentsOfDirectory(atPath: hosts.path)) ?? [] {
                guard let maker = Int32(name), !isHost(maker) else { continue }
                try? FileManager.default.removeItem(at: hosts.appendingPathComponent(name))
            }
        }
    }

    /// Whether a program of this name is `product`, a tide-host when not
    /// given, or a copy of it under a name of its own, `<product>.<tag>`.
    static func isHost(named name: String, of product: String = "tide-host") -> Bool { name == product || name.hasPrefix(product + ".") }

    /// Whether `pid` is a running tide-host's.
    private static func isHost(_ pid: Int32) -> Bool {
        var name = [CChar](repeating: 0, count: 64)
        return proc_name(pid, &name, UInt32(name.count)) > 0 && isHost(named: String(cString: name))
    }
}

/// The signals that ask a process to end.
public enum Signals {
    /// Has SIGTERM, SIGINT and SIGHUP end this process by `exit`, which runs
    /// what `atexit` holds, with the status a shell gives such an end: from
    /// its first use on.
    public static let exit: [DispatchSourceSignal] = [SIGTERM, SIGINT, SIGHUP].map { signal in
        Darwin.signal(signal, SIG_IGN)
        let source = DispatchSource.makeSignalSource(signal: signal, queue: .global())
        source.setEventHandler { Darwin.exit(128 + signal) }
        source.resume()
        return source
    }
}
#endif
