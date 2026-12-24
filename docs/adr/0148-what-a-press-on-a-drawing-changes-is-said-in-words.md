# 0148 · What a press on a drawing changes is said in words

Accepted 2026-12-24, Claude for Felix, from the QA trial of 0.1.222 (Fresko, a syrup seller's nine bottles). A press on a bottle pours a cup, the act done all day; a press on the name under it opens the syrup. The names had their chevron and the bottles nothing. Two reviews said so on every display, each time as a Review item under AD-145, which names no sign that must be there.

## Decision

The catalog gains AD-229: where a press on a part of a drawing changes something, words on the screen at rest say what, on every display, at every text size, and after the first press too. It names what is no such sign (the chevron of a name that opens, a symbol without a word, a hover, VoiceOver's label) and what it is not for: a stock control, a gesture that repeats a visible control, a part that only opens.

The entry is the sentence's one home: `help screens` prints it (The acts of a drawing), and the reviewer is given it with the catalog. The sign to draw is one line in the subject's own words, "Press a bottle to pour a cup"; the act's word on each part where parts differ or no line fits. The test of a warning is unchanged.

## Measured

Fresko's first screen redrawn with each sign, on the iPhone and the Mac, light, English, the default text size. A fresh call for each answer saw one picture, under a name that told nothing, and was asked of the bottle, the name, the ice and the count: can it be pressed (sure, maybe, no), and what does a press do. Five answers a sign and display, 60 in all:

| Sign | The bottle, iPhone | The bottle, Mac | What a press on it does |
|---|---|---|---|
| None, as built | maybe 5 | maybe 5 | opens, or pours |
| The line | sure 5 | sure 5 | pours a cup, 10 |
| "Pour" on each bottle | sure 5 | sure 5 | pours, 10 |
| A cup and a drop on each bottle | maybe 5 | maybe 5 | pours a cup, 10, as a guess |
| A button for the chosen bottle | maybe 5 | maybe 5 | chooses it, or opens |
| None, a cup just poured, Put It Back shown | maybe 5 | maybe 5 | pours, or opens |

The name was "sure" to open in all 60. The last row is the screen a line gone after the first press leaves.

The line over the word: both told all, and the word covers the level a bottle is there to show, nine times.

`review run` on `list-loaded`, all its variants on the displays named, three runs each:

| Screen | AD-229 |
|---|---|
| Fresko as built, iPhone and Mac | a warning, 3 of 3 |
| Gudiparan, whose acts are two worded buttons, iPhone and iPad | none in 3 |
| Fresko with the line, iPhone and Mac | none in 3 |

With the line, two of the last three runs gave it a Review item for its place, against the first bottles' pourers or among the day's facts: `help screens` says where it stands.

## Rejected

- A rubric question on the entry: a no to one is always a Review item.
- A sentence in AD-145, for the same reason: its question is one.
- A rule on the evidence: it holds a button's label and the words drawn, not whether they name one act.
- The line gone after the first press, as for a part that opens: the act changes the data.

## Limits

One app and one judge model; stills. The line was drawn on both Duo displays, in dark and at the largest text size, and looked at, not asked of. Whether a person reads the line before the first press was not measured.
