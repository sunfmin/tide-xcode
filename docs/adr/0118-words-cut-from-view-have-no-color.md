# 0118 · Words cut from view have no color

Accepted 2026-12-22, Claude for Felix, from the QA trial of 0.1.186 (Khipu, iPhone Duo's inner display). A sideways `ScrollView` runs on under an inspector's glass; `.clipped()`, as `help layout` asks, ends it at the room's edge. A button cut 14 pt into the room showed 3 pt of its text's box, no glyph in it, and the host read the ground as the text's color: a `contrast` error at 1.00:1, which no explanation clears. Without `.clipped()`, the next button's words, blurred under the glass, read 1.07:1. It extends [ADR 0039](0039-text-as-drawn.md).

## Decision

Words more than half of whose box a view that clips them cuts, and words that scroll under the glass of a sidebar or an inspector on iOS, wholly or partly, give their element no color. `contrast` counts it `unjudged`.

Words are under a column's glass where the outermost scroll view they are in is not within that column: those a column scrolls itself are its own, and are read.

A control that draws several texts is read in those left.

## Rejected

No color for a text cut at all: one mostly in view shows its color, and a fault there would go unseen. The accessibility frame against the scroll view's: `.clipped()` is no scroll view, and the scroll view runs on past it.

## Limits

Words under a column's glass that no scroll view holds are read as they show. The Mac host tells no column's glass, so words under it there are read.
