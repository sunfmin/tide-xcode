# 0040 · A capture is one screen, and says what it leaves out

Accepted 2026-12-16. Claude, for Felix, from the trial of 0.1.51: on the iPhone at `accessibility3` a form's pickers, toggle and notes lay below the edge, in no picture and no element, and neither `evidence` nor the review of 208 captures said so. It amends [ADR 0021](0021-captures.md).

## Decision

Each host measures its scroll containers as it reads a frame. Where one holds more than it shows, the capture carries `beyond`, the points of content above and below, and left and right of a container that scrolls sideways past the screen's edge. `evidence` names each such state with its variants, and the reviewer is told that what lies beyond was not seen. It blocks nothing: a long list runs past any screen.

A scenario that names an item, `scroll:`, is captured scrolled to it in every variant. The rest of a form is then a state like any other, with no second kind of capture for coverage, the rules or approval. A scenario scrolled to an item its capture does not show is `failing`.

A list scrolls by the heights it estimates for rows not yet laid out, so one scroll stops short at a large text size (150 pt, iOS 27.2). The host scrolls to a newly given item again until that moves nothing, then reads the frame.

An element scrolled out of its scroll view is none of the capture, though the window holds its frame, as over a drawing a Form stands under. One an edge cuts keeps its whole frame, the window's edge or a scroll view's; its pixels are read in the part shown.

On the Mac a scroll view runs on under a split view's inspector or sidebar: what lies wholly there is none of the capture either, whether the view clips or not. Read of the columns' frames, not the view's insets, which hold the app's margins too. (Amended 2026-12-22, Claude for Felix.)

## Rejected

- Capturing the rest of every long screen unasked: each needs an id of its own in coverage, scope and approval, no live session shows it, and a list of forty rows makes pages nobody reviews. A scenario costs one capture a variant, only where the app's author wants it.
- One frame as tall as the content: no device shows it.
- A cut element's frame cut too: a button scrolled half out would be a target too small, a fault no app can correct.

## Limits

Only height is measured: a row that scrolls sideways is not named. A text view's own lines and a picker's wheel are the control's, not the screen's.
