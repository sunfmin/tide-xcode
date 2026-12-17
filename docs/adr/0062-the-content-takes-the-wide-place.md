# 0062 · A drawing takes the wide place, and the review holds the app to it

Accepted 2026-12-17, Claude for Felix, after three QA trials (0.1.76, 0.1.78, 0.1.79) kept the starter's split view for a chart, a tray's cells and a grid of jars: drawn in the 280 pt sidebar, small, beside a pane saying nothing was selected. Each passed. [ADR 0060](0060-the-starters-habits-kept-with-a-reason.md) had the plan give a reason for the empty pane, and the reason given was about the pane, not about which side gets the room.

## Decision

On a regular-width iPad and the Mac the content decides the layout. Rows of words go in a split view's sidebar, the opened item beside them, as the starter's to-do. A drawing, a grid or a chart takes the window's width, and the item it opens goes in an `.inspector`, a sheet or a push. The plan's line on the first screen says which, and how wide the main content is.

`help design` works the second from the starter's `AppRoot`, a view in place of `split` and a parameter of the list screen, as the cheapest way to take it. The starter stays a to-do with its split view.

The reviewer raises one Warning, as for a kept habit: AD-148 first, AD-164 after it, no element. It fires when the first screen with content, on a regular-width iPad or the Mac, draws the signature, a grid, a chart or a drawing in the sidebar beside an empty pane. A reason that speaks only of the pane does not answer it.

The iOS host draws a capture once the controllers shown, and where each is drawn, have held still for 50 ms, within its second for a transition. SwiftUI shows an inspector or a sheet some turns after the state asks for it, before any transition: a grid app laid out this way drew no inspector in 5 to 20 of its 48 captures of an opened item, and none of 144 since, at about 10 s more for its 240 captures.

## Rejected

A choice at `new`, or a module `add` brings: a second root kept in the starter, built and tested on every platform, for a change of two dozen lines an app makes once.

A rule that measures the sidebar's elements: a sidebar of rows of words with a symbol each is right, and a symbol is not a drawing by its frame.
