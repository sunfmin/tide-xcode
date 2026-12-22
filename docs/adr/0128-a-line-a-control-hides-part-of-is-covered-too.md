# 0128 · A line a control hides part of is `covered` too

Accepted 2026-12-23, Claude for Felix, from the QA trial of 0.1.200 (Mohl, iPad at accessibility3). A squeezed name drew its second line, the one saying what is late, past its own frame and under the filled button below it. The line lost its foot, less than half of it, so nothing was marked. It extends [ADR 0100](0100-words-under-an-opaque-drawing-are-covered.md).

## Decision

A text half hidden or less, a twentieth or more of the ink of one of its lines under what another control draws opaque after it, marks its element `under` that control, by the text's words and the control's label and id. The rule `covered` warns, naming both, keyed apart (`:under`) from words hidden whole.

The share is of the ink of one line, not of the text's box: a name's second line hidden by a third is a sixth of its box, and a box reaches past its letters, so a button at its edge hides some of it and no letter. The bound is measured: the trial's line, cut at its letters' feet, lost 6.9% of its ink; at 20 pt a cut at the feet took 6.6% or more, and one below them 3.1% or less, but of a line full of tails ("gypsy"), which loses 7% with half of them. No control hid any part of a line in the benchmark's 356 captures.

A text no element shows as its own is told on the control. As for `covered`, what scrolls under a control that does not scroll with it is not marked, nor is what a sheet stands over.

## Rejected

A text drawn past its element's frame: many are, over nothing, and are read whole. A lower bound for every drawing: a card, a ring or a picture meets a text's edge by design, and only a control's own fill is known to be one a layout pushed there.

## Limits

What ADR 0100 does not see hides nothing here either: a control's fill that is translucent, glass or a material. The element's color is still read, off the part shown.
