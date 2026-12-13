# 0021 · Captures fail honestly and draw what a user sees

Accepted 2026-12-14. Claude, for Felix, from the reading-log trial of 2026-12-13: two iOS capture runs failed naming an unrelated Info.plist warning, a third named nothing, and an unchanged fourth passed. It amends [ADR 0017](0017-ios-host.md).

## A failure names its cause

When the iOS host's app ends, its error is the crash report macOS wrote of it since its launch: the exception, the crashed thread's top frames, the report's path, and the command, scenario and variant it was drawing. When the app writes nothing within 60 s of its launch, the error names its main thread's innermost frames, sampled, and its console's last lines, each with its time; the app is then ended and launched once more, saying so on stderr. Before, it was left running until a 20-minute watchdog ended it.

The trial's silent app waited on cfprefsd: turning on accessibility writes a preference that a loaded Mac left unanswered. Written on a thread of its own beside the library's load, every launch hung in dyld (13 of 13), so it stays on the main thread, and is not written when an earlier launch left it on.

## What is drawn

A Mac capture draws its window active, as a user sees it: AppKit asks the window, not SwiftUI's environment, whether to tint a prominent button. Its focus is where a window shown on screen puts it, so a sidebar's selected row draws the accent, not the grey of a list without focus. A glass AppKit tints, a prominent toolbar button's platter, is filled with its tint as the window server composites it on screen, not left as plain as its neighbours. A field takes focus only when the session's presentation names it.

A session of the WebDriver endpoint draws a scenario after its steps in a window opened anew, whether it opens on it, selects it or resets it, as `captures` does: the version the owner approves in Moonlight is the frame `inspect` judges by digest. Amended 2026-12-14, Claude for Felix: a select had drawn the scenario before its steps, so no approvable version was that frame. A flow that acts steps out starts from a scenario without them.

tide-xcode passes the project's platforms to the host, and a capture of a platform it does not declare is neither drawn nor owed. The standard variants give each appearance at the base text size and the largest text size apart. The iOS host's app on the Mac draws every text size as Large, so it leaves the largest uncovered, saying why, rather than draw it no larger.

## Limits

iOS's SwiftUI on the Mac overflows the main thread's stack drawing a `Stepper` in a grouped Form section with a clear row background, in the trial and again in a host test. Which of the two triggers it is not settled. A screen captured here uses buttons in its place.

Amended 2026-12-14, Claude for Felix, after a second trial's sheet held one: `check` names each `Stepper` inside a `Form` on iOS or iPadOS. A scenario that ends the app costs only itself: the app is launched again for the rest, and the scenario is `uncovered` with the crash.

After a crash macOS lists the app as running for more than 30 s, so a relaunch takes another identifier.
