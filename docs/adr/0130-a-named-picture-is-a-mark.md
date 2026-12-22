# 0130 · A picture with its name is a drawing's mark

Accepted 2026-12-23, Claude for Felix, from the QA trial of 0.1.204 (Nanduti, a cloth of lace wheels on the Mac). `card` left a drawing alone only while the host read no words off its marks, yet `help screens` asks each mark that opens for its name and a chevron. An app that followed the help explained the same warning in nine scenarios.

## Decision

`card` leaves out a container that holds two or more marks, at most one plain button, and nothing else. A mark is a button whose words the host does not read, or one that holds a picture beside them:

- 66 pt or more both ways, larger than any push button macOS draws round a 44 pt label;
- three times as tall, or more, as the lines its words take in its width;
- no List row, whose height is what it stacks.

The one plain button is for what is done to the marks (Nanduti's "Cut It Free"). Two are a card's. A stock control's part, as the scroll bar of a long drawing, is not counted.

## Measured

Over the trials' kept Mac evidence, a row of words is at most 2.8 times its lines' height; Nanduti's wheels are 4.9 or more. Its nine findings went. In the other evidence files with a `card` finding, five apps, none went and none came.

## Rejected

Any worded button as a mark: a filled box round push buttons is the shell the rule is for.

## Limits

A mark whose long name fills most of it (2.5 to 2.9 in some trials) is a plain button here, and so are words written over a drawing's strokes (Dudhiya's days, 2.2). A card round two captioned pictures passes as a drawing.
