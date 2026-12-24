# 0155 · A mark for what is gone is drawn as a lack

Accepted 2026-12-24, Claude for Felix, from the QA trial of 0.1.225 (Moscje, a fly box whose point is which flies are left). A first review found the empty places faint, and the app made them whole bright hooks. The next three reviews said 14 times that they read as bare hooks still in the box, each time as a Review item, which blocks nothing: no entry says how a mark is both seen and not taken for a thing.

## Decision

The catalog gains AD-230: a mark for what is not there is drawn as the hole, the broken outline or the flat shadow the thing left, never as a whole thing that could be there itself, unless visible words by it say what is gone or how many are left. It is made to be seen by its shape and by words, never by more contrast. A total for the whole screen and VoiceOver's label are no such words.

It names what it is not for: an empty place a system control draws, a thing done or disabled and still there, a screen with no content yet.

The entry is the sentence's one home. `help screens` prints it (What is gone from a drawing), `help concepts` gives it to the calls that draw the sketches, `help design` points there.

The reviewer is told to cite first the entry that names a fault itself, before a general one it also falls under, as the entry cited decides the severity. The test of a warning is unchanged.

## Measured

`review run` on `list-loaded`, all variants of the displays named, fresh runs:

| Screen | AD-230 |
|---|---|
| Moscje as built, iPhone and iPad | a warning, 5 of 6 |
| Moscje with "1 of 4 here" added under each name, its marks as they were | none in 3 |
| Dagal (the pale shape a key left on a sooted wall), iPad and Mac | none in 6 |

Each of the eight warnings asks for a hole and a count in words, none for more contrast.

Two earlier wordings failed. With no word on which entry to cite first, 4 of 6 runs on Moscje warned; one of the others named the fault whole under AD-147, a Review item. With "no shadow cast" told of the lack, one run of three warned of the soft edge round Dagal's pale shape.

Moscje's winning sketch, on the iPad under an earlier wording, had a warning in 2 of 3, both at the largest text size alone, where its counts are covered. At the default size, where they show, none.

## Rejected

- A rubric question on the entry: a no to one is always a Review item.
- A sentence in AD-147 or AD-145, whose questions are rubric questions too.
- A least contrast for such a mark: it is what made the hooks.
- Words beside a drawn hole too: a calendar's missed days would fill it with them.

## Limits

Two apps and one judge model; stills. The marks redrawn as holes were not reviewed. The words given to the sketches' calls were not tried on a new app. The instruction on which entry to cite first bears on every review, and was measured on these two apps alone.
