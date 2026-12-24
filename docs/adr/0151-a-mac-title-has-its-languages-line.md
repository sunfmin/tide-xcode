# 0151 · A Mac window's title has its language's line

Accepted 2026-12-24, Claude for Felix, from the starter in Urdu: its capture's title lost the lowest dot of پاسپورٹ and read یاسپورٹ, with no finding. It extends [ADR 0114](0114-words-a-clipped-room-cuts-are-truncated.md).

## Decision

The host gives the window's title the line it has in an app running in the variant's language, by Core Text's language attribute on its font. A font whose line is the same in that language is left alone.

A title whose glyphs still run more than a point past a view of the title bar that clips them is `truncated`, `cut` at `top` or `bottom`: the app cuts it too. The rule names the title and what an app can do; `help scripts` says why.

## Measured

macOS 27.3, the title a text style's semibold 15 pt. The height of its line, in an app launched with `-AppleLanguages` and in a capture before this:

| Language | App | Capture before |
|---|---|---|
| Urdu, Burmese | 25 pt | 19 pt, cut |
| English | 19 pt | 19 pt |

By the attribute Khmer and Tibetan have 25 pt, Thai and Hindi 23, Arabic and Persian 20. The titles tried in English, Arabic, Persian, Thai and Hindi kept every pixel of their capture. A running app drew the Urdu title whole, and cut a Burmese title's feet in English. The host's own test of the title holds both.

## Rejected

The title drawn by the host itself, past its line: it would hide the cut an English app does make.

The process's language changed for each variant: a process reads it once, as it starts.

## Limits

The attribute's name is in no header: a macOS that drops it cuts these titles in the capture again, and `truncated` says so.
