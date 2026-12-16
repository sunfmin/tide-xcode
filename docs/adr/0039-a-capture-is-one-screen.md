# 0039 · A capture is one screen, and says what it leaves out

Accepted 2026-12-16. Claude, for Felix, from the trial of 0.1.51: on the iPhone at `accessibility3` a form's pickers, toggle and notes lay below the edge, in no picture and no element, and neither `evidence` nor the review of 208 captures said so. It amends [ADR 0021](0021-captures.md).

## Decision

Each host measures its scroll containers as it reads a frame. Where one holds more than it shows, the capture carries `beyond`, the points of content above and below. `evidence` names each such state with its variants, and the reviewer is told that what lies beyond was not seen. It blocks nothing: a long list runs past any screen.

A scenario may name the item its finished frame is scrolled to, `scroll:`. The rest of a form is then a state like any other: captured in every variant, covered by the rules and approved in Moonlight with no second kind of capture. A scenario scrolled to an item its capture does not show is `failing`.

The host reads a scrolled session once it has settled. A list scrolls by the heights it estimates for rows not yet laid out, so the first scroll stops short at a large text size, and the view scrolls once more when they are.

## Rejected

- Capturing the rest of every long screen unasked: each needs an id of its own in coverage, scope and approval, no live session shows it, and a list of forty rows makes pages nobody reviews. A scenario costs one capture a variant, only where the app's author wants it.
- One frame as tall as the content: no device shows it.

## Limits

Only height is measured: a row that scrolls sideways is not named. A text view's own lines and a picker's wheel are the control's, not the screen's.
