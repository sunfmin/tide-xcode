# 0124 · What runs past the window's side is `past_edge`

Accepted 2026-12-22, Claude for Felix, from the QA trial of 0.1.197 (Kapoaka, iPhone and Mac, en and mg). At accessibility3 two buttons whose words could not wrap (`.fixedSize()`) made a vertical scroll view's stack 488 pt wide in a 393 pt window. Its drawing lost a column of tins and a button its chevron, and `review request` found nothing: the words in view were whole, and `truncated` reads words. It extends [ADR 0114](0114-words-a-clipped-room-cuts-are-truncated.md), whose limit was the window's own edge.

## Decision

An element whose frame runs more than a point past the window's leading or trailing edge, where no sideways scroll view holds it, is a warning of a rule of its own, `past_edge`. Its message names the element, how far its edge lies from the window's leading one, and the window's width.

A capture says where each sideways scroll view stands, `sideways`: one whose content is wider than it by a point or more. An element is held by one where the middle of its part in view lies in it. `beyond` cannot tell this: it is of one container, the one a frame is scrolled in, and names no place.

Left out are what runs on under a sidebar's or an inspector's column at that edge, hidden elements, a stock control's parts, and the containers and bars whose content is judged itself.

What a column stands over is told by the order the host reads: the pane's elements before the column's own.

## Measured

279 evidence files, 158 app directories, three platforms: 104 distinct findings, 96 true (94 of one app's chart dots, 2 of a shelf cut beside an inspector) and 8 false, all a sideways row in evidence from before `sideways`; that screen drawn again has none. The trial's screen, drawn again, has the picture ending at 488 pt and the button at 472 in 393.

## Rejected

- `truncated`: an explanation is keyed by rule and element, so one of cut words would clear a cut box.
- One finding for the whole screen: the wide element that causes it may be any of them, and each has its own key to explain.

## Limits

Evidence from before `sideways` says only that a width is scrolled, in `beyond`, and then its whole capture is not judged. A described picture that fills the window past its edges by design is found, and explained. An element wholly past the edge is in no evidence.
