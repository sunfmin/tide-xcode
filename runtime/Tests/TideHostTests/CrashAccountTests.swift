#if os(macOS)
import Foundation
import XCTest

@testable import TideHost

/// The frames a real `tide-host draw` accounts for as it crashes where no
/// view does: in C, in a library whose constructor crashes as the host
/// loads it.
final class CrashAccountTests: XCTestCase {
    var scratch: URL!

    override func setUpWithError() throws {
        scratch = FileManager.default.temporaryDirectory.appendingPathComponent("tide-crash-account-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: scratch, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: scratch)
    }

    /// The signal that ended a host given a library of `source`, and its account.
    func crash(_ source: String) throws -> (signal: Int32, account: CrashReport) {
        let (code, library) = (scratch.appendingPathComponent("crash.c"), scratch.appendingPathComponent("crash.dylib"))
        try source.write(to: code, atomically: true, encoding: .utf8)
        let built = try Command.run(["xcrun", "clang", "-O1", "-dynamiclib", "-o", library.path, code.path])
        XCTAssertEqual(built.status, 0, built.output)
        let host = Process()
        host.executableURL = Bundle(for: CrashAccountTests.self).bundleURL.deletingLastPathComponent().appendingPathComponent("tide-host")
        host.arguments = ["draw", "--package", scratch.path, "--product", "Crash", "--library", library.path, "--revision", "r"]
        host.environment = ProcessInfo.processInfo.environment.merging(["TMPDIR": scratch.path]) { $1 }
        host.standardInput = FileHandle.nullDevice
        host.standardOutput = FileHandle.nullDevice
        try host.run()
        host.waitUntilExit()
        XCTAssertEqual(host.terminationReason, .uncaughtSignal)
        return (host.terminationStatus, try XCTUnwrap(CrashAccount.read(of: host.processIdentifier, in: scratch)))
    }

    /// A function that made no frame of its own, as a small one in C makes
    /// none, crashes: the one that called it is named after it, once.
    func testTheCallerOfAFunctionWithNoFrameIsNamed() throws {
        let (signal, account) = try crash("""
            __attribute__((noinline)) int leaf(volatile int *at) { return *at; }
            __attribute__((noinline)) int calls(long at) { return leaf((volatile int *)at) + 1; }
            __attribute__((constructor)) static void crash(void) { calls(8); }
            """)
        XCTAssertEqual(signal, SIGSEGV)
        XCTAssertEqual(Array(account.frames.prefix(2)), ["leaf (load-0.dylib)", "calls (load-0.dylib)"])
        XCTAssertEqual(account.frames.filter { $0.hasPrefix("calls ") }.count, 1, "\(account.frames)")
    }

    /// The frames end where the crashed thread's stack does: a frame
    /// pointer at its top, past which lies memory that is no frame, here
    /// one that would name `beyond`, is not followed.
    func testNoFrameIsReadPastTheTopOfTheStack() throws {
        let (_, account) = try crash("""
            #include <pthread.h>
            #define SIZE (1 << 20)
            static _Alignas(1 << 14) char memory[SIZE + (1 << 14)];
            void beyond(void) { __asm__ volatile("nop\\nnop\\nnop"); }
            static void *run(void *top) {
            #if __arm64__
                __asm__ volatile("mov x29, %0\\nbrk #1" :: "r"(top));
            #else
                __asm__ volatile("movq %0, %%rbp\\nint3" :: "r"(top));
            #endif
                return 0;
            }
            __attribute__((constructor)) static void crash(void) {
                void **top = (void **)(memory + SIZE);
                top[1] = (char *)beyond + 4;
                pthread_attr_t attributes;
                pthread_attr_init(&attributes);
                pthread_attr_setstack(&attributes, memory, SIZE);
                pthread_t thread;
                pthread_create(&thread, &attributes, run, top);
                pthread_join(thread, 0);
            }
            """)
        XCTAssertEqual(account.exception, "EXC_BREAKPOINT (SIGTRAP)")
        XCTAssertEqual(account.frames, ["run (load-0.dylib)"])
    }
}
#endif
