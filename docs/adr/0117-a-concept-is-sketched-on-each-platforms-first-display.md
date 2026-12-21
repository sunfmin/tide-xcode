# 0117 · A concept is sketched on each platform's first display

Accepted 2026-12-22, Claude for Felix, amending [ADR 0115](0115-each-concept-is-judged-on-a-sketch-of-its-first-screen.md), after the QA trials of 0.1.178 and 0.1.185: Sele (0.1.178) and Kumys (0.1.185), both tools of one value on iPad and Mac, built their first screen as the phone's column scaled up, inking 16% and 22% of the 13-inch iPad's tiles, where Takt, of the same kind, inks 35% with its figure and value side by side. The sketch judged was one display's, and nothing showed the concept at the other widths it ships at.

## Decision

The concepts' sketches are drawn in one draft on the first display of each platform the project targets (the iPhone's 393 × 852, the iPad's 1032 × 1376, the Mac's window), a `--variant` apiece. Each capture is copied to `design/sketches/<letter>-<display>.png`, and the concept's `Sketch:` line names every one in backticks. A project of one platform may keep `design/sketches/<letter>.png`.

`tide-xcode check` refuses with `bad_project`, before it builds, a concept whose `Sketch:` line names fewer sketches than the project has platforms, as well as one naming a path that is no PNG under design/sketches (`concept_problems` in `project/concepts.mbt`).

`help screens` names a tool of one value's wide layout: the figure and the value with its control side by side, the tool's other things a column or shelf at readable size. The reviewer raises a `review` on a wide first screen of that kind whose content spans under about two thirds of the window's width or leaves its lower half bare, unless the plan's Reference gives a reason why one column is the subject's form.

## Rejected

- Sketching every variant: the choice is still one of direction, and one display per platform shows each width it ships at.
- Holding which display each sketch is of: the paths are the project's to name, and the count catches the sketch drawn once.
