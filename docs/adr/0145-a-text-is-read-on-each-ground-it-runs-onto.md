# 0145 · A text is read on each ground it runs onto

Accepted 2026-12-24, Claude for Felix, from the QA trial of 0.1.220 (Gudiparan, iPhone Duo unfolded, dark, fa-AF). A white note's first line ran from a drawn sky onto a kite's pale paper, and its last word was lost there. The host read the whole text on the sky and passed it. A reviewer measured the word at 2.2:1 and gave a warning, which the settlement made a Review item.

It amends [ADR 0053](0053-a-picture-in-a-control.md) and adds to [ADR 0140](0140-a-faults-severity-is-settled-by-its-test.md).

## Decision

Where a line of a text stands partly on another ground than the rest, in a picture, a shape or a fill it runs onto, the text is read on the one it shows least on. Such a stretch is told by its ink: over a width half the line's height, more of it differs from the line's ground than letters cover.

A stretch in the text's own color leaves the text with no color, counted `unjudged`: no pixel tells whether words are lost in it. One that holds nothing in the text's color changes nothing.

A ground that runs smoothly from color to color is followed, as before, and is no other ground.

The reviewer is told that a text, or any part of one, it measures under what AD-075 asks is a warning, and the settlement that such a point decides a fault though one finding alone makes it.

## Evidence

The trial's dark capture reads 1.19:1, white on the kite's cream; its light one 12.6:1, black on the kite's blue.

The settlement's question of that note, asked with the new words, was answered a warning 5 times of 5. With the old words it was too, 3 of 3: the trial's answer did not come back, so this shows the new words do no harm, not that the old ones failed often.

## Rejected

Leaving every such text unmeasured: a word lost at 2:1 would still pass the rule.

Judging any stretch of ink wherever a text stands: an emoji in a line on a plain ground would be read as its ground, an error no explanation clears.

## Limits

A word's own highlight, drawn with the text and in no layer of its own, is not read as another ground. Nor is a shape under less of a line than half its height each way.

## Texts joined into one element

Added 2026-12-24, Claude for Felix, from the QA trial of 0.1.225 (Moscje, iPhone). A numbered step joined for VoiceOver was an error of 1.09:1: its sentence, on the page, was read on its number's disc, which the page's drawn grain had the host take for a ground the sentence ran onto.

A text on a shape or picture that holds only some of the texts an element joins is read on that ground alone, and the rest clear of it. The faintest answers for the element, so a number lost on its disc is found too.

It is judged by the element's one size, though a large number on a disc may need less.
