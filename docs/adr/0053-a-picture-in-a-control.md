# 0053 · A picture in a control is no text and no fill

Accepted 2026-12-16, Claude for Felix, after a trial whose quilt of `Canvas` buttons was an error at 1.94:1, two cloths read as words, and 61 prominent actions. It narrows [ADR 0039](0039-text-as-drawn.md).

## Decision

Neither a control's text color nor its prominence is read where it draws a picture: a `Canvas` or an image, each of which SwiftUI draws in a layer of its own class. A caption beside the picture and a fill around a symbol are read as before. Text over a picture is unjudged.

## Rejected

The button's size, as `mac_sizing` tells a tile: a large `.borderedProminent` button is as large, and a quilt's small blocks are smaller. Accessibility: a label reads the same over a picture as over words.

## Limits

A picture put together from shapes is still read as words and a fill: SwiftUI draws a button's own background in the same layers.
