# 0101 · A heading under the screen's figure is its section's

Accepted 2026-12-20, Claude for Felix, from the QA trial of 0.1.162 (Potz, a well's log). `type_scale` raised 8 warnings on one heading, "Evenings", over a grid of rows under the log's leading figure, which `help screens` asks for. The fix it named could not be followed: a section's heading larger than the figure would outrank it.

## Decision

A heading the app lays out itself, with a figure above it (text no heading, title 3 or larger) and content under it, heads a section. `type_scale` compares it with what is under it, up to the next heading, by the rules of a stock section's header ([ADR 0035](0035-form-rows-as-drawn.md)).

Above and under are read within one split view's column, or the Mac's sheet, by the part of an element the window shows. Content the capture cuts off counts, as `beyond` tells of it: at the largest text a heading may stand last in the window.

A heading with no figure above it, or nothing under it, is the screen's, compared with all its text. A Mac sheet is a screen of its own: neither its heading nor the window's is compared with the other's text. (Amended 2026-12-22, Claude for Felix.)

An inspector's heading is compared with what the inspector holds, told by width, so text scrolled past the foot is still its column's. The content's heading is still compared with all the window's text. (Amended 2026-12-22, Claude for Felix, from the QA trial of 0.1.198.)

An element that joins several texts, as a readout and its words for VoiceOver (`.accessibilityElement(children: .combine)`), is told by its largest text's size: the host writes it as `largest` beside `points`, which stay the smallest's, as contrast asks ([ADR 0039](0039-text-as-drawn.md)). (Amended 2026-12-22, Claude for Felix, from the QA trial of 0.1.197.)

A heading in a side column, with content under it there, heads a section too, compared with what is under it in that column alone. A column is what shares its width; it is a side one where text stands wholly before it, on the leading side, and none of its own above its first heading. No container tells it: the host reports none for a plain stack. The leading column's heading may be the screen's, so it stays compared with all text. (Amended 2026-12-24, Claude for Felix, from the QA trial of 0.1.218.)

The count of a capture's text sizes takes both, `points` and `largest`: by `points` alone a page of six sizes read as four. (Amended 2026-12-24, Claude for Felix, from the QA trial of 0.1.218.)

A button's label is a figure too, where its words are drawn: its `largest` is the largest text the control draws, which a label set by `.accessibilityLabel` does not say. The section under it ends at the screen's next line, text set as one above the first heading and further from the row over it than the section's rows are apart. (Amended 2026-12-24, Claude for Felix, from the QA trial of 0.1.222.)

## Rejected

Leaving every figure out of the comparison: a screen's title smaller than a text under it would no longer warn.
