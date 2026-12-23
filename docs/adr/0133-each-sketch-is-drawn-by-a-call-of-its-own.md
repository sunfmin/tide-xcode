# 0133 · Each sketch is drawn by a call of its own

Accepted 2026-12-23, Claude for Felix. It amends [ADR 0126](0126-concepts-are-taken-before-any-is-preferred.md) and [ADR 0129](0129-the-sketches-are-judged-before-any-screen-is-built.md).

In three trials of three, 0.1.201, 0.1.204 and 0.1.205, the author had written one concept's real screens before the judges answered, twice outside the project, where `evidence` does not look. That concept, B, won all its judgements. Its rivals were drawn by the same author, partly with B's drawing: Hamla's plan from above was B's side view laid in strips.

## Measured

Fresh sessions, each given one concept, the brief and the sample, drew the losers again, then B too for the two trials whose pairs had moved. The trials' own judge calls, word for word, judged three rounds of each set:

| Trial | Pair | Old sketches | Losers drawn alone, B's old | All three drawn alone |
|---|---|---|---|---|
| Nanduti | B, C | B, B, B | tie, C, C | B, B, B |
| Nanduti | A, C | A, A, A | C, C, C | C, C, C |
| Hamla | B, C | B, B, B | tie, tie, C | B, B, B |

No other pair moved, nor any of Tisreo's. In the middle column the finish check named B less finished: the fuller drawing took the pair, though the judges were told to leave the finish out. Drawn evenly, B won again, so these trials built the right concept. The order of the losers still changed.

## Decision

Each sketch is drawn by a call that has one concept and no other. A sketch the finish check names goes back to such a call. The author writes no screen of any concept, in the project or out of it, before the judges answer, and meanwhile does what needs no sketch: the first build, the model's tests, the strings. `tide-xcode help concepts` says both.

## Cost

One such call took 173 and 221 s, the calls run at once. The step takes about 280 to 330 s with one draft, against a target of 300.

## Limits

No file shows who drew a sketch or what lies outside the project, so no check holds this.

## Rejected

Leaving the step, with a screen written ahead at the author's own risk: right had no pair changed its winner.
