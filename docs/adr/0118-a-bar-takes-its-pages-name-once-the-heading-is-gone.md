# 0118 · A bar takes its page's name once the heading is gone

Accepted 2026-12-22, Claude for Felix, amending [ADR 0046](0046-words-that-do-not-fit.md), from the QA trial of 0.1.186 (Khipu): with the starter's empty bar, nothing on a scrolled item said which one was open, and a sheet's heading was read blurred through Cancel. The inspector's bar is from that of 0.1.190 (Sgraffit, iPad).

## Decision

On iOS and iPadOS the starter's opened item and its editor say their name as the page's heading, whole however long, and in the bar, as an inline title, once no part of the heading shows below it. While any does, the bar says none, so the name is never said twice. From the moment the heading meets the bar, the bar has the page's own ground, opaque; at rest it has no band. `PageHeading` in the starter's `Screens.swift` holds both screens to it.

In an inspector, whose ground is the system's glass, the bar has no ground of its own: the page is drawn only below the bar, which shows the inspector's glass and nothing of what scrolled past. An app that opens its item there says so, `named(_:once:onGlass:)`, as `help layout` writes it.

An inline bar between its buttons holds about 20 characters, so the system may end a longer name there. `truncated` does not mark a bar's title on iOS or iPadOS in a capture scrolled down its page, as the heading or the large title said it whole. At rest it is judged as before.

The starter's scenarios `detail-end` and `edit-item-end`, on an item whose note is longer than an iPhone's screen, draw each. `edit-item-end` is one of the editor sheet's flow, which an app that keeps no editor deletes with it ([ADR 0093](0093-the-starters-flows-no-task-names-are-deleted.md)).

## Rejected

- `scrollEdgeEffectStyle(.hard)`, as before: it blurs what passes under the bar and does not hide it. At `accessibility3` a section's header showed behind the title and the back button (iOS 27.2).
- The page's color on an inspector's bar, as elsewhere: a #FFFFFF band over the glass in light, and in dark translucent, the note read behind the title and Close (iOS 27.3).
- An empty bar always, as before: it cuts nothing, and names nothing once scrolled.
- The name in the bar always: said twice at rest, and cut there with a long name or at an accessibility size.
