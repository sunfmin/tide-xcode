# 0030 · The Mac's captures draw in a process of their own

Accepted 2026-12-15. Claude, for Felix, from the tea-shelf trial of 2026-12-15: the macOS host was ended by SIGTERM after 22 captures, and `evidence` discarded them all as "captured nothing". No limit of tide-xcode's ended it: the host's log names a memory guard, which ended the largest process, tide-host at 2108 MB, while the machine held 68 GB. It amends [ADR 0021](0021-captures.md) and [ADR 0023](0023-host-failure-costs-its-platforms.md).

## Decision

`tide-host captures` on the macOS host builds the library once, then draws through `tide-host draw`, a process of its own, as the iOS host draws through its app. The run itself loads no prototype and stays small, so what ends or hangs the drawing leaves the run, and the captures written, whole. On the reference prototype's 30 captures the drawing peaks at 237 MB, where the one process reached 1016 MB, the PNGs the same byte for byte.

A command the host does not answer within 60 s, or during which another process ends it, has its session drawn once more in a host launched anew. Failing again, the session costs itself alone, on either host: its scenario is `uncovered`, with the session's log line, and the scenario's other variants are drawn. Before, a second hang failed the run. A crash costs the scenario the rest of its variants once it has come again (amended below).

A host that does not launch again keeps what it drew, and names each scenario left `uncovered`.

## Amended 2026-12-24: a crash is said as it comes, and drawn once more

Claude, for Felix, from the QA trial of v0.1.223: a `ViewThatFits` crashed both hosts at every drawing, and for two minutes `evidence` said only "0 of 15 captures drawn". The host now marks each crash in its log as it learns of it, and `evidence` prints it at once. A session that crashed is drawn once more; a second crash, or one with the top frames of an earlier scenario's, is the app's, named by the first frame that is not the system's, and the scenario is drawn no more. A crash that does not come again costs nothing.

The iOS host waited 60 s for each command to an app that had ended, as its pipe does not end with it; it now asks whether the app runs. [ADR 0154](0154-the-mac-host-accounts-for-its-own-crash.md) says how the macOS host learns of a crash.

## Limits

There is no limit on the whole run: each session is judged by its own.

`serve`, `replay` and `measure` draw on the macOS host in their own process, as before; `screenshots` draws as `captures` does since [ADR 0161](0161-a-capture-is-drawn-by-an-app-started-in-its-language.md).
