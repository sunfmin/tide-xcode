# 0077 · An ellipsis is read in a whole line of one text

Accepted 2026-12-18, Claude for Felix, after a trial (Kistu, on tide-xcode 0.1.96) had two Mac List rows marked `truncated` that were not cut. It extends [ADR 0046](0046-words-that-do-not-fit.md).

## Decision

A Mac List row's one element is read for an ellipsis in each text the canvas tells it draws, line by line. Read across the row, its ring, 18 pt tall beside a name and a line under it, joined the two into one line; at half the contrast of the white name, pieces of the grey line under it were three dots alike, on a selected row drawn whole. Where the canvas tells no words, the row is read whole, as before.

No ellipsis is read in a text, or a row, that the edge of the window or of a scroll view cuts. What shows of it is not all of its lines: at the sidebar's foot, the dots over an Arabic name's letters showed above the edge, three alike.

Of a text, only the part its letters are drawn in is read, not the box of its layer: in Arabic at 29 pt that box ends 6 pt under them. On an iPhone at accessibility3 it took in the foot of the torn paper a note stands on, whose ragged hairline read as three dots, on a note whole in view and on one scrolled under the head of its list (Sabat, a 2026-12-23 QA trial of 0.1.208).

Two lines are told apart by the rows between them that hold no letter's edge, a step of color within two pixels, not by the rows of the ground's one color: Kelir's row of two lines, on lamplight running 1.6:1 from side to side, was read as one line, in which letters are as small as dots, and `truncated` with both lines whole (a 2026-12-24 QA trial of 0.1.219, iPad and Mac). A scenario's step only moved the row onto that part of the light.

## Rejected

Pictures and shapes left out of the row's pixels: the canvas told neither of the ring, drawn with the row's words. A taller least for a dot: a row's lines are of any size, so one joined line's height says nothing of its text's.

## Limits

The texts' rects of Kistu's selected row were not recorded: its fixture holds them as the canvas tells a `Label`'s, measured from its pixels. Measured on macOS 27.2.
