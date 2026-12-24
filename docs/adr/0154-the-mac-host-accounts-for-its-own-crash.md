# 0154 · The macOS host accounts for its own crash

Accepted 2026-12-24, Claude for Felix. A view that crashed the macOS host was named by nothing, and cost 81 s, where the same view on the iPad was named. The host read the crash from macOS's report. macOS writes 25 reports of one process name and then none, `tide-host` had them, and each of the crash's two drawings waited 40 s for one. It amends [ADR 0030](0030-mac-captures-in-their-own-process.md).

## Decision

A `tide-host draw` that crashes writes its own account as it dies: the signal, the crashed thread's frames, and what the libraries left for a crash report to say, such as Swift's fatal error with its file and line. The host that launched it reads the account once the process has ended, and waits for no report.

The process then dies of its own signal, so macOS's report, when it writes one, is of the crash where it was.

A crash that left no account is looked for in macOS's reports for 5 s. A Mac process's report came 0.3 s after its end, measured; the 40 s are for a simulator's app.

A host ended by SIGTERM, SIGKILL, SIGINT or SIGHUP writes no account: another process ended it, and that is no crash of the app's.

## Limits

- The handler has a stack of its own on the main thread, where views are drawn, so a view that recurses without end is named. Another thread that fills its stack leaves no account.
- A crash inside `malloc` or the loader may hold a lock the handler needs. It is ended after 5 s, and what it wrote by then is read.
- The system's functions that keep their names to themselves are `<redacted>`, where macOS's report names them.
- A SIGSEGV another process sends reads as a crash of the app's.

## Rejected

- The host run under a new name each time, which macOS reports at once: a copy of the program for each run, and 25 reports of each left in the person's folder.
- Swift's own backtrace, `SWIFT_BACKTRACE`: text for a person, from a second program that must be allowed to read the first.
- The host's stderr read for "Fatal error": it names the line that trapped, which for an index is the standard library's, not the view.
