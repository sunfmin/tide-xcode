# 0115 · Each concept is judged on a sketch of its first screen

Accepted 2026-12-21, Claude for Felix, after the owner proposed it on 2026-12-21, from Matt Pocock's `prototype` skill, its UI branch. It extends [ADR 0083](0083-concepts-that-differ-in-kind-come-first.md) and [ADR 0089](0089-concepts-are-equal-and-judged-by-another.md).

The judge read the concepts' words alone, and a concept reads better than it builds: Hgieg's "an opened piece, pressed, is held up to the light and its glass glows" was built as a text button; logs whose concepts each named their own picture were built as one figure, bars and segmented range. No one saw the alternatives side by side, and the owner had no chance to choose before the build.

## Decision

Once the plan's Brief is the app's own, each concept is sketched before the pairs are judged: its first screen, `list-loaded` on sample data, as throwaway SwiftUI in the project, one view per concept behind a switch of the app's state, each shown by a scenario of its own (`sketch-a`, …), drawn in one draft of one variant, the project's first display, light, the first locale, large. No tests, no other state. Each capture is copied to `design/sketches/<letter>.png` and the concept names it, a line `- Sketch: `design/sketches/<letter>.png``.

The judge is the same fresh call with shuffled letters, given each pair's sketches beside their words, and the `Judged by:` line says so. It may name parts to combine ("A's first screen with C's figure"), and the plan records it. When the owner is at hand, the sketches go to Moonlight as one project, and the owner's pick, or note on parts, wins over the judge's. The sketch code is deleted once the winner is chosen; the PNGs stay as the record, the plan naming the winning one.

`tide-xcode check` refuses with `bad_project`, before it builds, a plan whose Brief is the app's own and whose concept names no `Sketch:`, names one that is no PNG under the project's design/sketches, or whose `Judged by:` does not say the call saw the sketches (`concept_problems` in `project/concepts.mbt`). The starter's plan, its Brief the starter's, is held to none of it.

QA trials record the sketches' seconds, aiming under about 300 s in all, and whether the built first screen matches its sketch. If they cost more and change neither the judged winner nor the built result, the trial log says so, and this step is reconsidered.

## Rejected

Sketching every scenario, or each concept in every variant: the choice is of direction, and one screen in one variant shows it in seconds.

A command that sketches or judges: the sketch is the app's SwiftUI, and the judge is the reviewer call `tide-xcode reviewer` already makes.

Checking that the judge looked at the pictures: no file shows what a call was given. The line says it, and a review can read the reviewer log.
