#if os(macOS)
import Foundation
import MachO

/// What a `tide-host draw` that crashes writes of it as it dies: its signal,
/// the crashed thread's frames and what the libraries said of it ("Index
/// out of range"). `MacHost` reads it once the process has ended, and waits
/// for no report of macOS's, which writes 25 of one process name and then
/// none (docs/adr/0154-the-mac-host-accounts-for-its-own-crash.md).
///
/// The account is records of C strings: `signal` and its number as one
/// byte, `frame`, its symbol and its image's path, `message` and its text.
public enum CrashAccount {
    /// The signals of a crash, each as macOS's report names it.
    private static let signals = [
        (SIGTRAP, "EXC_BREAKPOINT (SIGTRAP)"), (SIGILL, "EXC_BAD_INSTRUCTION (SIGILL)"), (SIGSEGV, "EXC_BAD_ACCESS (SIGSEGV)"),
        (SIGBUS, "EXC_BAD_ACCESS (SIGBUS)"), (SIGABRT, "EXC_CRASH (SIGABRT)"), (SIGFPE, "EXC_ARITHMETIC (SIGFPE)"),
    ]
    /// The most frames written: a view's own may lie under hundreds of the system's.
    private static let depth = 512
    nonisolated(unsafe) private static var file: Int32 = -1

    private static func path(of pid: Int32, in directory: URL) -> String {
        directory.appendingPathComponent("crash.\(pid)").path
    }

    /// Has this process write its account, should it crash, into its
    /// `TMPDIR`. Called on the main thread, whose handler then has a stack
    /// of its own: a view that recurses without end has used up the thread's.
    public static func arm() {
        guard let directory = ProcessInfo.processInfo.environment["TMPDIR"] else { return }
        file = open(path(of: getpid(), in: URL(fileURLWithPath: directory)), O_WRONLY | O_CREAT | O_TRUNC | O_CLOEXEC, 0o600)
        guard file >= 0 else { return }
        let size = 1 << 17
        var stack = stack_t(ss_sp: malloc(size), ss_size: size, ss_flags: 0)
        sigaltstack(&stack, nil)
        for (signal, _) in signals {
            var action = sigaction()
            action.__sigaction_u.__sa_sigaction = { CrashAccount.write($0, $2) }
            action.sa_flags = SA_SIGINFO | SA_ONSTACK
            sigaction(signal, &action, nil)
        }
    }

    /// The handler. The crash may hold any lock, malloc's among them: it
    /// allocates nothing, and one that waits all the same is ended in 5 s,
    /// what it wrote by then kept.
    private static func write(_ signal: Int32, _ context: UnsafeMutableRawPointer?) {
        for (each, _) in signals { Darwin.signal(each, SIG_DFL) }
        Darwin.signal(SIGALRM, SIG_DFL)
        alarm(5)
        put("signal")
        var number: (CChar, CChar) = (CChar(signal), 0)
        withUnsafeBytes(of: &number) { put($0.baseAddress!.assumingMemoryBound(to: CChar.self)) }
        if let state = context?.assumingMemoryBound(to: ucontext_t.self).pointee.uc_mcontext?.pointee.__ss {
            #if arch(arm64)
            putFrames(at: UInt(state.__pc), from: UInt(state.__fp), link: UInt(state.__lr))
            #else
            putFrames(at: UInt(state.__rip), from: UInt(state.__rbp), link: 0)
            #endif
        }
        putMessages()
        // Held until this returns: the process then dies of its own crash,
        // where it was, as macOS's report has it.
        raise(signal)
    }

    /// The function at `at`, then each that called it, from the frame at
    /// `from`; `link` is the caller arm64 keeps in a register.
    private static func putFrames(at: UInt, from: UInt, link: UInt) {
        put(frame: at)
        let top = UInt(bitPattern: pthread_get_stackaddr_np(pthread_self()))
        let bottom = top - UInt(pthread_get_stacksize_np(pthread_self()))
        /// Whether a frame's two words, the caller's frame and the return address, lie in the stack.
        func holds(_ frame: UInt) -> Bool { frame >= bottom && frame < top - 16 && frame % 8 == 0 }
        var frame = from
        // A function that made no frame of its own has its caller there alone.
        let link = plain(link)
        if link > 1, holds(frame), link != caller(frame), symbolStart(link - 1) != symbolStart(at) { put(frame: link - 1) }
        for _ in 0..<depth {
            guard holds(frame) else { return }
            let back = caller(frame)
            guard back > 1 else { return }
            // The call, not what follows it, which may be the next function.
            put(frame: back - 1)
            let next = UnsafePointer<UInt>(bitPattern: frame)!.pointee
            guard next > frame else { return }
            frame = next
        }
    }

    private static func caller(_ frame: UInt) -> UInt { plain(UnsafePointer<UInt>(bitPattern: frame + 8)!.pointee) }

    /// An address without the signature arm64e keeps in its high bits.
    private static func plain(_ address: UInt) -> UInt { address & 0x7fff_ffff_ffff }

    private static func symbolStart(_ address: UInt) -> UnsafeMutableRawPointer? {
        var found = Dl_info()
        return dladdr(UnsafeRawPointer(bitPattern: address), &found) != 0 ? found.dli_saddr : nil
    }

    private static func put(frame address: UInt) {
        var found = Dl_info()
        let known = dladdr(UnsafeRawPointer(bitPattern: address), &found) != 0
        put("frame")
        if known, let symbol = found.dli_sname { put(symbol) } else { put("?") }
        if known, let image = found.dli_fname { put(image) } else { put("") }
    }

    /// What each library left for a crash report to say, `message` in its
    /// `__crash_info` (`crashreporter_annotations_t`): Swift's fatal error
    /// with its file and line, an exception's reason.
    private static func putMessages() {
        for index in 0..<_dyld_image_count() {
            guard let header = _dyld_get_image_header(index) else { continue }
            var size: UInt = 0
            guard let info = getsectiondata(UnsafeRawPointer(header).assumingMemoryBound(to: mach_header_64.self), "__DATA", "__crash_info", &size), size >= 16,
                  let message = UnsafeRawPointer(info).load(fromByteOffset: 8, as: UnsafePointer<CChar>?.self), message.pointee != 0 else { continue }
            put("message")
            put(message)
        }
    }

    private static func put(_ text: StaticString) { _ = Darwin.write(file, text.utf8Start, text.utf8CodeUnitCount + 1) }
    private static func put(_ text: UnsafePointer<CChar>) { _ = Darwin.write(file, text, strlen(text) + 1) }

    /// The account the process `pid` left in `directory`, its `TMPDIR`; nil
    /// when it left none.
    static func read(of pid: Int32, in directory: URL) -> CrashReport? {
        guard let data = FileManager.default.contents(atPath: path(of: pid, in: directory)) else { return nil }
        var words = data.split(separator: 0, omittingEmptySubsequences: false).map { String(decoding: $0, as: UTF8.self) }[...]
        var signal: Int32?
        var frames: [CrashReport.Frame] = []
        var messages: [String] = []
        while let kind = words.popFirst(), let word = words.popFirst() {
            switch kind {
            case "signal": signal = word.utf8.first.map(Int32.init)
            case "frame": frames.append(.init(symbol: word, image: words.popFirst() ?? ""))
            default: messages.append(word.trimmingCharacters(in: .whitespacesAndNewlines))
            }
        }
        guard let exception = signals.first(where: { $0.0 == signal })?.1 else { return nil }
        return CrashReport(exception: exception,
                           termination: messages.isEmpty ? nil : messages.joined(separator: "; "), stack: frames)
    }
}
#endif
