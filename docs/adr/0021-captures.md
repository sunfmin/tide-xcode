# 0021 · Captures fail honestly and draw what a user sees

Accepted 2026-12-14. Claude, for Felix, from the reading-log trial of 2026-12-13: two iOS capture runs failed naming an unrelated Info.plist warning, a third named nothing, and an unchanged fourth passed. It amends [ADR 0017](0017-ios-host.md).

## A failure names its cause

When the iOS host's app ends, its error is the crash report macOS wrote of it since its launch: the exception, the crashed thread's top frames, the report's path, and the command, scenario and variant it was drawing. When the app writes nothing within 60 s of its launch, the error names its main thread's innermost frames, sampled, and its console's last lines, each with its time; the app is then ended and launched once more, saying so on stderr. Before, it was left running until a 20-minute watchdog ended it.

The trial's silent app waited on cfprefsd: turning on accessibility writes a preference that a loaded Mac left unanswered. Written on a thread of its own beside the library's load, every launch hung in dyld (13 of 13), so it stays on the main thread, and is not written when an earlier launch left it on.

## What is drawn

A Mac capture draws its window, and its sheets, active, as a user sees it: AppKit asks the window, not SwiftUI's environment, whether to tint a prominent button. Its focus is where a window shown on screen puts it, so a sidebar's selected row draws the accent, not the grey of a list without focus. A prominent toolbar button's glass draws its tint. A field takes focus only when the session's presentation names it. On the iOS host one the app focuses itself, such as a new item's title, stays without focus. Amended 2026-12-15, Claude for Felix: a view focuses after its frame is drawn, so an iPad's selected row was captured in the accent 37 times of 40 and in the grey of a list without focus 3 times; waiting for the focus brought the keyboard, which scrolled the field off the screen, and taking it away left the row grey. The Mac draws the app's own focus, its cursor with it.

A session of the WebDriver endpoint draws a scenario after its steps in a window opened anew, whether it opens on it, selects it or resets it, as `captures` does: the version the owner approves in Moonlight is the frame `inspect` judges by digest. Amended 2026-12-14, Claude for Felix: a select had drawn the scenario before its steps, so no approvable version was that frame. A flow that acts steps out starts from a scenario without them.

tide-xcode passes the project's platforms to the host, and a capture of a platform it does not declare is neither drawn nor owed. The standard variants give each appearance at the base text size and the largest text size apart. The iOS host's app on the Mac draws every text size as Large, so it leaves the largest uncovered, saying why, rather than draw it no larger.

## Limits

On the Mac, iOS's SwiftUI recurses without end drawing any `Stepper` in an iPhone variant, a phone idiom overridden on an iPad-idiom process, and the app ends at the stack guard; no linked stack size ends it. An iPad variant draws it, and so do the kept simulators `captures` draws in, so `check` names none. Amended 2026-12-14, Claude for Felix: this blamed a grouped section or a clear row background before.

A scenario that ends the app costs only itself: the app is launched again for the rest, and the scenario is `uncovered` with the crash.

After a crash macOS lists the app as running for more than 30 s, so a relaunch takes another identifier.
