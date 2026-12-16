# 0039 · A text's color is measured, and what is not judged is counted

Accepted and amended 2026-12-16, Claude for Felix, after a trial whose 0 errors hid text at 2.1:1 to 3.2:1: no host had written a text's color or size, and nothing said so. It amends [ADR 0003](0003-design.md).

## Decision

A text's size and weight are read from its view; its color, and what it is drawn on, from the frame's pixels. Accessibility names a color too, but macOS answers the label color for a row drawn in grey, and no view knows what vibrancy and glass make of one. The color is the pixel furthest in contrast from the ground, as a glyph's edges are smoothed toward it.

A control's label is judged as a text is: a List row is a button. Its frame also holds an icon and lines of several colors, so it is cut into runs of ink, those twice as wide as tall are words, and the faintest is the one answered, with the smallest of its fonts.

Where the pixels do not tell, the fields are left out. `review request` and `review check` count under `unjudged` what each rule lacked, by reason.

A measured color is near its token's, not equal to it, so `off_token` judges no text of a capture.

A container's fill is read where no bar covers or fades it. iOS 27.2 fades what scrolls from a bar to the window's nearer edge, white to #F8F8F9, so a container wholly there has no fill, and is counted unjudged. Nor has one with less than 3 points left in the open: a separator's edge was read as a section's fill.

## Text the system draws

The section headers of a Mac's sidebar, 2.1:1 in both appearances, are macOS's own in every app: counted unjudged, as an error no explanation clears would have each app restyle the system. Nothing else the system draws is excused. iOS's `secondaryLabel`, 3.4:1 on white, is what an app accepts by leaving a default in place, and a `foregroundStyle` corrects it.

An iPhone's or iPad's stock section header, 3.6 to 3.9:1 in light, is one such default: an error, and the finding says how to color it. Rejected: counting it unjudged as the Mac sidebar's. A `foregroundStyle` corrects this one, and a pixel's color does not tell iOS's grey from the same grey of the app's.

A Mac's switch draws no words, and a graphical `DatePicker` none the app sets: neither has a text color. A `DatePicker`'s field is read between the round ends of its border, which passed for words fainter than its digits.

So the starter's quiet text is a grey of its own, `text.secondary`, over 4.5:1 on every surface and on the sidebar's glass, in place of the system color it took on 2026-12-14. Rejected: the label color for all of it, which tells a done item from an open one by its check and strike alone.

## Limits

Smoothing has small text on the Mac measured fainter than its color: 2.85:1 at 10 pt as 2.65:1. As no explanation clears an error, small text up to a tenth under its need is unjudged, not faint; large text is drawn whole and has no such margin.

Text 18 pt and above is asked 3:1, so a quiet row passes at the accessibility sizes and fails at the default.

## A picture in a control

Amended 2026-12-16, Claude for Felix, after a trial whose quilt of `Canvas` buttons was an error at 1.94:1, two cloths read as words, and 61 prominent actions.

Neither a control's text color nor its prominence is read where it draws a picture: a `Canvas` or an image, each of which SwiftUI draws in a layer of its own class. A caption beside the picture and a fill around a symbol are read as before. Text over a picture is unjudged.

Rejected: the button's size, as `mac_sizing` tells a tile. A large `.borderedProminent` button is as large, and a quilt's small blocks are smaller. Nor does accessibility tell: a label reads the same over a picture as over words.

A picture put together from shapes is still read as a fill: SwiftUI draws a button's own background in the same layers.
