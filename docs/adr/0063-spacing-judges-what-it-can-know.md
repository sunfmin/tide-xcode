# 0063 · Spacing judges a constant of the app's, measured on the trials

Accepted 2026-12-17, Claude for Felix. `spacing` had 18 issues for false findings, each mended by one more exception, and was the largest part of a review's warnings. It saw rectangles and took any two in one container for a distance somebody chose.

## Decision

It judges what a stack's spacing sets between the app's own elements. Those are what the system does not place: no `container`, no stock `part`, nothing in a bar or the sidebar, no row as wide as a stock section, none a sibling partly covers. A gap off the scale warns only as a constant does: the same between two pairs or more, and within a point in every variant of its screen. A gap of a point is a seam.

A gap between two texts on two grounds is not judged: one stands on a shape the other is not on (a step's digit in its disc), whose edge the evidence does not hold. Nor is a gap between two rows that each hold such a pair, digit to digit or words to words: the disc may make the row's height.

An edge 1 to 4 pt off the one stacked above it warns where the offset holds in every variant. Each is the first of its row: a control in the middle of a row is placed by the row, so its offset to a text above is chance (takt, 0.1.172). This replaces the exceptions of [ADR 0035](0035-form-rows-as-drawn.md) and [ADR 0057](0057-an-ipads-inspector.md) for `spacing`.

## Measured

`uv run scripts/spacing-marks.py <binary>` runs `review check` over every evidence file the trials kept (152, 71 app directories, iOS, iPadOS and macOS) and scores its distinct findings by their marks in `fixtures/spacing/marks.json`, each true, false or unsure with its cause. A new finding is marked there, and a false one answered by the rule.

| rule | true | false | warnings | screens with a true fault |
|---|---|---|---|---|
| 0.1.84's | 195 | 732 | 2558 | 29 |
| app's elements, repeated | 120 | 126 | 379 | 43 |
| and rows, seams | 120 | 40 | 252 | 43 |
| and steady gaps | 120 | 10 | 164 | 43 |
| and steady edges (this) | 120 | 8 | 145 | 43 |

All of Vedbod's 41 and Darak's 52 true findings stay. 0.1.84 counts one edge many times over (Reunion's hour names, 85). The 8 left are a Mac grouped Form's rows in evidence from before its host marked them, and the undo bar once.

## Rejected

Judging every gap the app's elements leave, unrepeated: ContentUnavailableView's own stack returns, 783 false. Three pairs where two do: Darak's shelves of three books go unjudged. One finding a distance, as `review`: it halves the warnings to 76, but true ones are corrected, not explained, and a key a pair keeps holds its explanation.
