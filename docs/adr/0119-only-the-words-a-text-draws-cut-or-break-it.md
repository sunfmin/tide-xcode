# 0119 · Only the words a text draws cut or break it

Accepted 2026-12-22, Claude for Felix, from the QA trial of 0.1.186 (Khipu, iPhone and Mac), where `truncated` erred both ways. It extends [ADR 0046](0046-words-that-do-not-fit.md).

## Decision

A line too narrow for its words by any width, whose pixels show an ellipsis, is cut: iOS drew "Count Tonight", 111.95 pt wide, as "Count Tonig…" in a bar's 111.5. Words that hold an ellipsis of their own need a point more, as a frame may be rounded to the pixel under their width.

A text is broken inside a word by the lines it draws, not by its label. One drawn on one line is whole ("66", labelled "67-manta 66"), and so is one of several lines where a line holds words its label does not.

## Rejected

The label compared with the drawing whole: an inline symbol is said and drawn as no letters, and a cut or hyphenated line is still the label's.

## Limits

Arabic, Indic and other letters that do not read back as they are said are judged by the label, unless drawn on one line. So is a text whose every line is found in a label that says more.
