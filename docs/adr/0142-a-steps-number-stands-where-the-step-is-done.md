# 0142 · A step's number stands where the step is done

Accepted 2026-12-23, Claude for Felix, from the QA trial of 0.1.215 (app Dagal, eleven house keys). `help screens` asked for the numbers on the picture for every step of every part, or for none. On five keys a step is done at the door, which was not drawn, and its number pointed at the key's teeth: "Lift the door by its handle". It adds to [ADR 0136](0136-every-part-of-a-drawing-is-drawn-to-open.md).

## Measured

On the 13-inch iPad, each arm by a fresh call given the old file and the rule. Fresh calls, told no names, judged pairs in both orders: which tells a person better what to do with their hands, and which is the better drawing. Votes for the first named:

| Pair | Part | Hands | Drawing |
|---|---|---|---|
| Number in the words alone, against old | Mill, Smithy | 8 of 8 | 8 of 8 |
| Door drawn, final words, against old | Mill, Smithy | 12 of 12 | 12 of 12 |
| Door drawn, final words, against words alone | Mill, Smithy | 12 of 12 | 12 of 12 |
| The same | Khetagurovs ("lean on the door") | 6 of 6 | 3 of 6 |
| One step, no number, against old | Kesaevs (turn the key) | 0 of 6 | 6 of 6 |
| The same | a windmill's hoist | 0 of 6 | 3 of 6 |
| The same | a windmill's chute | 0 of 6 | 6 of 6 |
| One step, a plain dot, against old | hoist, chute | 0 of 8 | 4 of 8 |

So the old won for the hands wherever a part has one step. On the key the judges called the gain small; on the hoist the number told which of two chains.

## Decision

A step's number stands on the picture where the step is done and nowhere else. A place off the part is drawn too; one left out has its number in the words alone. A part with one step has no number where the part itself says the place, and keeps its 1 where the place could be one of several. Where a step is done is a fact of the sample, never a default. `help screens` says how.

Under these words no number of the eleven keys ends at a place its step is not about, and the windmill's seven parts keep every number.

## Cost

The call took 282 s, the one for words alone 166 s. The key is drawn smaller where a door stands under it.

## Limits

Two apps, one judge model, stills. The calls changed a finished file; none drew from nothing. Two judges of twelve would have the Mill's push at the bow, not the collar.

## Rejected

- Numbers in the words alone as the first answer: true, but it lost to the drawn door.
- No numbers on a part with a step done elsewhere: not drawn, as it also drops the true ones, which the judges used.
- A dot for a lone step: read as a bullet, or a hole in the chute.
