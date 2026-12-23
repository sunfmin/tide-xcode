# 0134 · A symbol's button is sized by its frame

Accepted 2026-12-23, Claude for Felix, from the QA trial of 0.1.206 (Acqua, on the Mac). Two round buttons, a minus and a plus of 13 pt framed 48 pt and 44, passed `mac_sizing`: the rule took a button that draws no words to be as tall as its drawing. The reviewer named them in its third review only, and blocked.

## Decision

The Mac host says where a button whose label is one SF Symbol draws it, the element's `symbol`. `mac_sizing` judges such a button by its height, 44 pt or more, when the symbol is shorter than that: the height is the frame's. A tile, 66 pt both ways, a drawing's marks and a keypad's keys stay as they were. A symbol's button is one of those marks only among others of a symbol, or where a button of none in its container is as large: the minus and plus stood in the shop's own container, beside the things drawn in it, and had passed as marks.

Accessibility says nothing of a symbol, so it is told by the layer SwiftUI draws it in: a mask it tints, a filled path that keeps clear of its layer's edges, or, in several colors, a layer of the kind words are drawn in that sets no font. A `Canvas` has a layer of its own, an image's is not tinted, and a shape fills the frame it is given. A ground under the symbol and a ring round it are part of its button; words, a picture or a second symbol beside it make a label that is no one symbol.

Buttons of one frame in one row of a container are judged alike: where the host reads no words off one that draws no symbol and is not covered, the others are drawings too. Amended 2026-12-24, after a trial whose eight drawn weights, a number struck on each, were warned of five at a time, as their numbers happened to be read.

## Rejected

Judging every wordless button by its height: a tray's cell and a day's picture are as tall as what they draw.

## Limits

A path of the app's own that stops short of its frame reads as a symbol, as does an image rendered as a template. On iOS and iPadOS, where 44 pt is the target, `symbol` is not read.
