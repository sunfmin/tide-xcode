# 0125 · Concepts are taken before any is preferred

Accepted 2026-12-22, Claude for Felix, from his finding that the concepts step had never chosen: in the 30 trial logs from 0.1.161 to 0.1.198 that record it, the concept written first won every judgement, in both orders. In 19 of 20 displays its sketch was also the most drawn, at a median 2.2 times the others. One author, settled on the first idea, wrote and drew its rivals. Full fields ([ADR 0089](0089-concepts-are-equal-and-judged-by-another.md)) do not make a rival.

It amends ADR 0089 and [ADR 0115](0115-each-concept-is-judged-on-a-sketch-of-its-first-screen.md).

## Decision

A fresh call, given the brief alone, names 8 to 10 first screens. The author adds its own, shuffled among them, and a second fresh call picks three, not told who wrote which. The three are sketched to one finish. A call that sees them all says whether one is less finished, and that one is drawn on before the pairs are judged. Of two tied at the top, the one that is not the author's first idea is built.

The plan's `Drawn from:` line says what was named and picked, and which letter is the author's first idea. A QA trial's row says which concept won and whether it was that one, so whether the step chooses is counted.

The steps are a topic of their own, `tide-xcode help concepts`, as `help design` had no room for them.

## Measured

On the briefs of three past trials, sketched anew by one fresh agent each and judged against the trial's own A, two calls a pair:

| Brief | Picked | Winner | Against the old A |
|---|---|---|---|
| Kapoaka | 1 of the author's, 2 fresh | a tie: a fresh one and the author's first | each won both orders |
| Pozu | 1 of the author's, 2 fresh | the author's first | won both orders |
| Sorochka | 1 of the author's, 2 fresh | a fresh one | won both orders |

The calls and drafts took 68 to 120 s, under the 300 s the sketches have. Writing the three sketches took 254 to 297 s more, and 137 s to finish one again; no trial had timed that part.

## Limits

Three briefs, one judge model. The author's own idea, drawn anew, beat its old sketch too, so part of the gain is the drawing. It is not all: two fresh concepts drawn as fully, Kapoaka's bus and Pozu's rope rail, lost to the old A.

## Rejected

Dropping the pairs, with one concept sketched and criticised: right had the old A never lost.

A check that reads `Drawn from:`: no file shows who named a concept, as ADR 0089 says of the judge.
