# 0086 · The Reference's numbers are measured on the first screen

Accepted 2026-12-18, Claude for Felix. The plan's `## Reference` names the kind of screen its first screen follows (ADR 0083's plans, `help screens`), and the reviewer was asked to weigh the capture against its numbers. In the three trials after it each first screen departed from a number of its kind unnamed, and no reviewer raised one.

## Decision

`review check` measures, in the rule `reference`, the numbers the element tree and the picture give, on the captures of `list-loaded` at `large`, keyed on the first kind the Reference names. A plan with no Reference, or one naming no kind, is not judged. Each finding is a `Review` on the bar (ADR 0085), blocking nothing.

- On every kind and platform, a list's row (a `container` stacked on another of its width, no header) carrying more than three things side by side, or holding more than three lines of text, read off the picture.
- For a log, a collection and a plan of a place, more than a quarter of the Mac's or a regular-width iPad's window bare below or beside the content, in the pane beside its sidebar.
- For a tool of one value, the readout's size, the points its host read where its figures can be of them, else their height over 0.705, SF's Latin figures' (Arabic-Indic ones are 0.78; a label set by `.accessibilityLabel` is said at 17 pt whatever is drawn): on the iPhone outside 28 to 100 pt or off the plan's own number by more than a tenth; in a wide window no larger than on the iPhone.

A departure the plan names, the text of a Reference line from its word `depart` on, is no finding where it names the number: `things`, `lines`, the `readout` with its `pt` or `size`, the wide window as `Mac`, `iPad`, `wide` or `window`. The reviewer weighs the rest of the Reference and raises no `review` for a number the rule measures.

## Measured

`uv run scripts/spacing-marks.py <binary> --rule reference` runs `review check` over every evidence file the trials kept and scores the rule's findings by their marks in `fixtures/reference/marks.json`.

On the 195 evidence files of 86 apps it raises 5 distinct findings, in the three trials, all true, none false; 8 plans have a Reference.

| measure | grybai | kiselo | shamba | somn, thota, eger (no Reference) |
|---|---|---|---|---|
| a row's things | 1 true, iPhone: 4 | none | none | none |
| a row's lines | 2 true, iPad: 5 | none | none | none |
| the wide window bare | not its kind | not its kind | 1 true, iPad: 39% | none |
| the readout | not its kind | 1 true, Mac: 62.5 pt figures as the iPhone's | not its kind | none |

The departures the plans name raise nothing: grybai's 64 pt drawing, kiselo's batches under the readout, shamba's grid, baka's rows of four lines.

## Rejected

A mark's label size on a plan of a place (shamba's iPhone labels, bold at about 15 to 17 pt where the kind gives footnote bold): the picture gives a line's height from its tallest letter to its lowest, which a descender moves by a quarter, so 13 and 17 pt overlap: the reviewer weighs it.

A row's things and lines from the element tree: a List row joins its texts into one button, and its picture and chevron are in no element.
