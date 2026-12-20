# 0103 · A broken word is read in the lines in view

Accepted 2026-12-21, Claude for Felix, from the QA trial of 0.1.163 (Neer, iPad and the unfolded iPhone Duo). A grid's cells, too narrow for their names, drew "Us-/tad" and names of a letter a line, and no rule found anything. It extends [ADR 0046](0046-words-that-do-not-fit.md).

Two things each silenced it. A label's text was told by the height of the box it is drawn in, as tall as CoreText wraps it: the window's foot cut the box, and iOS hyphenated "Dupattas" into a line CoreText does not set.

## Decision

The host reads the lines SwiftUI draws a text in from the text's own drawing, as it reads its fonts. A box whose lines are the words of one of a label's texts, but for the system's hyphens, is that text's. The text is broken where its widest word is wider than the box and a line in view, whole but for what hangs under its letters, ends inside a word. One whose broken word is past the window's foot is not: nobody sees it there.

Lines that do not read back as the words said are judged by the box's height, uncut, and the lines CoreText wraps the text in. Arabic and Indic ones do not, nor do those of a label that says other words than it draws.

## Rejected

Any box narrower than the widest word, cut or not: a grey line's box is narrower than the name over it. CoreText's height with room for more lines: how many hyphens add depends on the language, and the room would take in other texts' boxes.

## Limits

A hyphenated or cut name whose lines do not read back, and whose box is not as tall as CoreText's, is not marked. Measured on macOS 27.2 and iOS 27.2.
