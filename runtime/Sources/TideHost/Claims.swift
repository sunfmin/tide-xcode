#if os(macOS)
import AppKit
import Foundation

/// Who the iOS host's app draws for: each pool has identifiers of its own,
/// and no host ever takes one of the other's, so workers' hosts never refuse
/// a person's live view, nor the reverse (docs/adr/0034-identifier-pools.md).
public enum Pool: String, CaseIterable, Sendable {
    /// Evidence, captures, tests and every other host: a worker's.
    case host
    /// What a person looks at: `tide-xcode live`.
    case live

    /// How many hosts of one pool run at once. The team's wildcard profile
    /// signs any identifier, so this bounds memory alone: an app was
    /// measured at 20 to 40 MB idle and up to 322 MB at its peak, so both
    /// pools full stay near 10 GB. `tide-xcode webdriver --help` says it.
    public static let most = 16

    /// The app's bundle identifiers: a Mac runs one instance of an iOS app,
    /// so each host running at once takes one no other app of them holds.
    /// The first of `host` has no number: the kept simulators hold their
    /// app under it.
    public var bundleIDs: [String] {
        (1...Pool.most).map { self == .host && $0 == 1 ? "dev.tidexcode.host" : "dev.tidexcode.\(rawValue).\($0)" }
    }

    /// Why a host gets no identifier of this pool: `holders` hold them all.
    func refusal(_ holders: String) -> String {
        "every identifier of the \(rawValue) pool of the iOS host's app, \(Pool.most) at once, is held by a running host (\(holders)): wait for one to end, or end its tide-host; an app whose tide-host has ended is taken back"
    }
}

/// Which process launched the iOS host's app under each identifier on this
/// Mac, its owner: one file an identifier in `directory`, naming the
/// owner's pid and the app's. macOS runs the app apart from its owner, so
/// an owner killed leaves it running, holding its identifier: an identifier
/// whose owner is gone is taken back when no other is free, and an owner
/// ending, however it ends but SIGKILL, ends every app it owns
/// (docs/adr/0022-ios-host-lifecycle.md).
struct Claims {
    struct Claim: Codable, Equatable {
        var owner: Int32
        var app: Int32?
    }

    /// What `take` answers: the identifier taken, with the stale app it
    /// ended and that app's owner, gone; or the live owner of each.
    enum Taken: Equatable {
        case taken(String, ended: Int32?, owner: Int32?)
        case held([String: Int32])
    }

    let directory: URL
    /// The process claims are made for.
    var me: Int32 = getpid()
    /// Whether `pid` runs.
    var alive: (Int32) -> Bool = { Darwin.kill($0, 0) == 0 || errno == EPERM }
    /// The pid of the app running under an identifier now. Asked of
    /// LaunchServices each time: `NSWorkspace`'s list changes only while
    /// the main run loop runs, which a command line tool's seldom does.
    var app: (String) -> Int32? = { NSRunningApplication.runningApplications(withBundleIdentifier: $0).first?.processIdentifier }
    /// Ends `pid` and waits until no app runs under the identifier.
    var end: (Int32, String) -> Void = Claims.endApp
    /// Ends `pid` at once, as `endAll` does on the way out.
    var kill: (Int32) -> Void = { _ = Darwin.kill($0, SIGKILL) }

    /// This user's claims, shared by every tide-host of theirs.
    static let shared = Claims(directory: FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent("Library/Caches/tide-xcode/ios-host-owners"))

    /// Claims the first of `candidates` that no app runs under and no live
    /// process owns, for `me`; when there is none, the first whose app's
    /// owner is gone, or that no one claimed, ending its app. An identifier
    /// `me` owns whose app runs is another host's of this process. Held:
    /// the owner of each, `me` among them.
    func take(_ candidates: [String]) -> Taken {
        locked {
            var owners: [String: Int32] = [:]
            var taken: (String, ended: Int32?, owner: Int32?)?
            for candidate in candidates {
                let claim = read(candidate)
                if let claim, claim.owner != me, alive(claim.owner) {
                    owners[candidate] = claim.owner
                } else if let running = app(candidate) {
                    if claim?.owner == me { owners[candidate] = me } else if taken == nil { taken = (candidate, running, claim?.owner) }
                } else {
                    taken = (candidate, nil, nil)
                    break
                }
            }
            guard let (candidate, ended, owner) = taken else { return .held(owners) }
            if let ended { end(ended, candidate) }
            write(candidate, Claim(owner: me))
            return .taken(candidate, ended: ended, owner: owner)
        }
    }

    /// Records the app `me` launched under `bundleID`, while `me` still owns
    /// it: a signal's exit gives it up on another thread, and another host
    /// may have taken it since (models/IOSAppLifecycle.tla, `Record`).
    func launched(_ bundleID: String, app pid: Int32) {
        locked { if read(bundleID)?.owner == me { write(bundleID, Claim(owner: me, app: pid)) } }
    }

    /// Gives up `bundleID` when `me` owns it.
    func release(_ bundleID: String) {
        locked {
            if read(bundleID)?.owner == me { try? FileManager.default.removeItem(at: file(bundleID)) }
        }
    }

    /// Ends every app `me` owns and gives up its identifier: what a process
    /// does on its way out.
    func endAll() {
        for (bundleID, claim) in all() where claim.owner == me {
            if let pid = claim.app ?? app(bundleID) { kill(pid) }
            try? FileManager.default.removeItem(at: file(bundleID))
        }
    }

    /// Every claim, by its identifier.
    func all() -> [String: Claim] {
        let files = (try? FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)) ?? []
        let ids = files.filter { $0.pathExtension == "json" }.map { $0.deletingPathExtension().lastPathComponent }
        return Dictionary(uniqueKeysWithValues: ids.compactMap { id in read(id).map { (id, $0) } })
    }

    /// The owner of each identifier `held` names, as a refusal says it.
    func owners(_ held: [String: Int32]) -> String {
        held.sorted { $0.key < $1.key }.map { "\($0.key) by \($0.value == me ? "this process" : "tide-host pid \($0.value)")" }.joined(separator: ", ")
    }

    private func file(_ bundleID: String) -> URL { directory.appendingPathComponent(bundleID + ".json") }

    private func read(_ bundleID: String) -> Claim? {
        (try? Data(contentsOf: file(bundleID))).flatMap { try? JSONDecoder().decode(Claim.self, from: $0) }
    }

    private func write(_ bundleID: String, _ claim: Claim) {
        try? JSONEncoder().encode(claim).write(to: file(bundleID), options: .atomic)
    }

    /// Runs `body` holding the directory's lock: one process claims at a time.
    private func locked<T>(_ body: () -> T) -> T {
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let lock = open(directory.appendingPathComponent("lock").path, O_CREAT | O_RDWR, 0o600)
        defer { if lock >= 0 { close(lock) } }
        if lock >= 0 { flock(lock, LOCK_EX) }
        return body()
    }

    /// Ends `pid`, then waits up to 10 s until LaunchServices lists no app
    /// under `bundleID`, so a launch under it is not refused as running.
    static func endApp(_ pid: Int32, _ bundleID: String) {
        Darwin.kill(pid, SIGKILL)
        let deadline = Date().addingTimeInterval(10)
        while Date() < deadline, NSRunningApplication.runningApplications(withBundleIdentifier: bundleID).contains(where: { $0.processIdentifier == pid }) {
            usleep(50_000)
        }
    }

    /// Ends the apps this process owns when it exits, and when SIGTERM,
    /// SIGINT or SIGHUP ends it: once, before its first claim.
    static let endOnExit: [DispatchSourceSignal] = {
        atexit { Claims.shared.endAll() }
        return [SIGTERM, SIGINT, SIGHUP].map { signal in
            Darwin.signal(signal, SIG_IGN)
            let source = DispatchSource.makeSignalSource(signal: signal, queue: .global())
            source.setEventHandler { exit(128 + signal) }
            source.resume()
            return source
        }
    }()
}

/// Whether this Mac's console session can show the iOS host's app: one of
/// this user, on the console, unlocked. An iOS app launched on a locked
/// session gets no scene and writes nothing until a 20-minute watchdog ends
/// it, so the host refuses at once instead (docs/adr/0022-ios-host-lifecycle.md).
enum Console {
    /// Why the app cannot be shown now, with the fix; nil when it can.
    static func refusal() -> String? {
        guard let read = try? Command.run(["/usr/sbin/ioreg", "-n", "Root", "-d1", "-a"]), read.status == 0 else { return nil }
        return refusal(Data(read.output.utf8), user: getuid())
    }

    /// The same, of `ioreg -n Root -d1 -a`'s plist.
    static func refusal(_ plist: Data, user: uid_t) -> String? {
        let root = (try? PropertyListSerialization.propertyList(from: plist, format: nil)) as? [String: Any] ?? [:]
        let sessions = root["IOConsoleUsers"] as? [[String: Any]] ?? []
        let mine = sessions.first { ($0["kCGSSessionUserIDKey"] as? Int).map(uid_t.init) == user && $0["kCGSSessionOnConsoleKey"] as? Bool == true }
        guard let mine else {
            return "this user has no session on this Mac's console, so the iOS host's app would get no window: log in at the console as this user (not only over SSH or behind another user's session), and keep it unlocked while iOS hosts run"
        }
        if mine["CGSSessionScreenIsLocked"] as? Bool == true {
            return "this Mac's session is locked, so the iOS host's app would get no window and write nothing: unlock the Mac, and keep the session unlocked while iOS hosts run (System Settings › Lock Screen: never start the screen saver or turn the display off on power, and never require a password after them)"
        }
        return nil
    }
}
#endif
