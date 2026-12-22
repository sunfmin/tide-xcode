# 0111 · Texts drawn over each other `overlap`

Accepted 2026-12-21, Claude for Felix, from the QA trial of 0.1.171 (raag, iPhone and iPad). Its octave wheel positions the notes' names round a ring (`.position`). At accessibility3 the names crowded each other and the numerals. A reviewer raised it as a `review`, and its fix offered capping the names' size; the next reviewer raised the cap as an AD-074 `warning`. The revision after let the names grow, `review check` passed, and `Sa` still touched `Re(k)`: no rule measured it. It extends [ADR 0100](0100-words-under-an-opaque-drawing-are-covered.md).

## Decision

Two texts SwiftUI draws whose shown boxes meet by more than a point each way mark an element `overlaps`, each pair once, by both texts' words and the element the other is of. A rule `overlap` warns, so a fix is checked whatever the reviewer of the day sees.

The host tells it from the text layers it already walks for `covered`, so texts one element joins (a button's label, `.accessibilityElement(children: .combine)`) are judged as texts of two elements are. A text is of the smallest text or control that shows it as its own words. A pair is named on the element of the text drawn first, or else of the other.

The reviewer is told a `fix` names no remedy another entry it is given makes a fault: capping Dynamic Type is never the fix for text a person reads (AD-074); labels that crowd are moved apart, or the layout grows with the text.

## Rejected

Frames of accessibility elements alone: the wheel's names are one button's label, with no element each. A text over a shape's or a picture's box: a ring's box holds labels that never touch its stroke. An error: an app may stack words on purpose, and no explanation clears an error.

## Limits

One text drawn twice in one box (a shadow) is no pair, nor a blank text, which draws no ink, and what its box meets, nor a text and one that scrolls under it, nor words `covered` hides. A text over a mark, a shape or a picture stays the reviewer's to find. Words AppKit or UIKit draw themselves are not read. Measured on macOS 27.2.
