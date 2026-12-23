# 0053 · A picture in a control is no text and no fill

Accepted 2026-12-16, Claude for Felix, after a trial whose quilt of `Canvas` buttons was an error at 1.94:1, two cloths read as words, and 61 prominent actions. It narrows [ADR 0039](0039-text-as-drawn.md).

## Decision

Neither a control's text color nor its prominence is read where it draws a picture: a `Canvas` or an image, each of which SwiftUI draws in a layer of its own class. A caption beside the picture and a fill around a symbol are read as before. Text over a picture is unjudged.

A control's text color, and what it is drawn on, are read inside the layers SwiftUI draws text in, a class no shape shares. Amended 2026-12-17, after a grey bar of shapes under words was read as them, 2.97:1. Each line of its words is read on the ground beside it. Amended 2026-12-23, after a band of the sky behind three lines was read as them, 1.30:1. A ground that runs smoothly from color to color is followed, and none of it is words. Amended 2026-12-24, after a lamp behind cream words was read as them, 1.28:1.

A picture that reaches into the box of a control's words, most of it outside the control, is none of them, unless a text stands on it. Amended 2026-12-23, after a peg over a note was read as its title, 1.41:1.

Words another element draws over a control are none of its own, nor is their copy there that VoiceOver is not told of. Amended 2026-12-24, after the brass under a sum struck over a button was read, 1.24:1.

A control that draws no words of its own there, an image or shapes alone, has no text color: it is unjudged. Amended 2026-12-19, after marks of shapes on a plan were errors at 1.33:1.

A text that stands on a picture of its own and draws no words there, but another text's, is that picture: an `image`, with no text and no text color. A `Canvas` given an `.accessibilityLabel` and no trait reads as static text on iOS. Amended 2026-12-20, after a boat's black was read as words, 2.44:1.

A button is prominent by a fill of its own, never by the ground it stands on, a color as well as a picture: with no opaque color, tinted glass or contents over most of it, what it stands on is left out. Amended 2026-12-23, after a bar's wood under a `.borderless` + made it prominent.

A container's fill is none of a picture's colors either, in it or behind it: what stands on a picture with no opaque color of the app's from side to side has no `background`. Amended 2026-12-23, after a `ScrollView` over tiles took one tile's shade.

## Rejected

The button's size, as `mac_sizing` tells a tile: a large `.borderedProminent` button is as large, and a quilt's small blocks are smaller. Accessibility: a label reads the same over a picture as over words.

## Limits

A ground that changes by over 1.25:1 in a few points may read as words.

Shapes hung over a control's edge, and a picture's shadow 4 points tall or more in a text's box, may still be read as words.

A picture put together from shapes is still read as a fill: SwiftUI draws a button's own background in the same layers.
