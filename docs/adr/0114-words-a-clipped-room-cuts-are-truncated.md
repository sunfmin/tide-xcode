# 0114 · Words a clipped room cuts are `truncated`

Accepted 2026-12-21, Claude for Felix, from the QA trial of 0.1.175 (Hinaki, iPad and Mac, en and mi). Its river is drawn in a vertical `ScrollView` `.clipped()` at the room's edge beside the inspector, as `help design` asks. At accessibility3 a trap's words placed beside it ran past that edge and were cut ("The black pipe tra"). `review request` found only `spacing`; the reviewer found it after 125 s, and again only it after the next revision. It extends [ADR 0111](0111-texts-drawn-over-each-other-overlap.md).

## Decision

A text, or a control's label text, whose glyphs run more than a point past the edge of a view that clips them (a `.clipped()` container, a scroll view), along an axis no scroll view between that view and the text scrolls, marks its element `truncated` and names the window's edge it runs past, `cut` (`right`). The rule `truncated` warns, its message naming the leading or trailing edge as the capture's direction reads it.

The host tells it from the text layers it already walks for `covered`: a layer that masks to its bounds bounds the room, and a scroll view whose content is longer than it along an axis opens the room along that axis for all it holds. A text's glyphs are read, not its box, which reaches past them.

## Rejected

The element's frame against a container's: a `.clipped()` room is no element, and a scroll view's frame does not say which way it scrolls. A scroll view's bounce: what lies past its content never scrolls into view, however it bounces.

## Limits

The window's own edge, with no view that clips, is not read as one. Words AppKit or UIKit draw themselves are not read. Measured on macOS 27.2 and iOS 27.2 (iPhone and iPad).
