# 0147 · The finish check asks for faults, not the less finished

Accepted 2026-12-24, Claude for Felix, from the QA trial of 0.1.222 (Fresko, a syrup seller's bottles). It amends [ADR 0126](0126-concepts-are-taken-before-any-is-preferred.md), [ADR 0129](0129-the-sketches-are-judged-before-any-screen-is-built.md) and [ADR 0133](0133-each-sketch-is-drawn-by-a-call-of-its-own.md).

The check, asked which sketches were less finished, named C and called A's flat ice and jute "background props". With C mended it named A, unchanged, for that ice and jute. A won all its six judgements. C's mend redrew it as edits, in 469 s; the check and mend took about 510 s of the trial's 2400.

## Decision

`help concepts` gives both questions word for word. The finish check asks a call a sketch, seeing that one alone, for four faults that make a picture unfit to be judged. The answer on a sketch not drawn again stands.

A mend is given at most three faults and may answer 12 edits and 4000 characters. Past either bound the sketch stays as it is, its letter on `Finish:`.

The judges are always told to leave the finish out, as the check no longer names a plainer drawing.

## Measured

The question, put to Fresko's kept sketches and to controls. Each answer took 6 to 16 s:

| Sketch | Faults found |
|---|---|
| A, unchanged | none in 10 alone, none in 10 beside B and C, C before its mend or after |
| B; C before its mend; C after | none in 8, 10 and 10 |
| A, its bottle a crossed box | the placeholder, 6 of 6 |
| A, its shelf labels smeared | the words, 6 of 6 |
| Tisreo's A, depths upside down | the numbers, 6 of 6 |

The mends of six trials, by the bytes of the answer:

| Release | Edits | Bytes | Seconds |
|---|---|---|---|
| 0.1.212 | 7; 6 | 927; 1215 | 30; 69 |
| 0.1.215 | 22 | 11 184 | 167 |
| 0.1.218 | 48 | 14 691 | 274 |
| 0.1.219 | 34 | 22 140 | 388 |
| 0.1.220 | 8 | 15 695 | 195 |
| 0.1.222 | 43 | 41 870 | 469 |

Fresko's 469 s was longer than any of its three drawings, 353 to 419.

Under the new bounds, two runs each, every answer kept to them (9 to 12 edits, 3038 to 3977 bytes), each `old` standing once in the file:

| Mend | Seconds |
|---|---|
| 0.1.220's again | 111, 142 |
| Fresko's C, three small faults | 136, 225 |
| Fresko's C, three that ask for a redrawing | 203, 242 |

None answered no edits. The rest of the time is the call's thought, which no bound on its answer holds.

## Rejected

- One call for all the sketches: it answered alike here, but nothing keeps another's picture out of its answer, and a mend has them all read again.
- A bound on edits alone: 8 edits held 15 695 bytes.

## Limits

One judge model. The smeared and boxed controls were made by hand. No bounded mend was compiled or drawn.
