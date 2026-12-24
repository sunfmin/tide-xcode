# 0151 · A Mac window's title has its language's line

Accepted 2026-12-24, Claude for Felix, from the starter in Urdu: its capture's title lost the lowest dot of پاسپورٹ and read یاسپورٹ, with no finding. It extends [ADR 0114](0114-words-a-clipped-room-cuts-are-truncated.md).

## Decision

The host gives the window's title the line it has in an app running in the variant's language, by Core Text's language attribute on its font. A font whose line is the same in that language is left alone.

A title whose glyphs still run more than a point past a view of the title bar that clips them is `truncated`, `cut` at that edge, `top`, `bottom`, `left` or `right`: the app cuts it too. The rule names the title and what an app can do; `help scripts` says why.

A title too long for its bar, which AppKit ends in an ellipsis, is `truncated` with no `cut`. AppKit's field says so (`expansionFrame`), not the picture: the title's accessibility frame is the bar's 52 pt, in which no one line is told. The rule lets it go where something else in the window shows the name whole, as the opened item's row does; a title has no width or text size an app can give it, so elsewhere its fix is the content or a shorter title. A title `cut` at an edge warns either way: it loses letters, not its end.

## Measured

macOS 27.3, the title a text style's semibold 15 pt. The height of its line, in an app launched with `-AppleLanguages` and in a capture before this:

| Language | App | Capture before |
|---|---|---|
| Urdu, Burmese | 25 pt | 19 pt, cut |
| English | 19 pt | 19 pt |

By the attribute Khmer and Tibetan have 25 pt, Thai and Hindi 23, Arabic and Persian 20. The titles tried in English, Arabic, Persian, Thai and Hindi kept every pixel of their capture. A running app drew the Urdu title whole, and cut a Burmese title's feet in English. The host's own test of the title holds both.

A title bar clips a title where its line ends too, in AppKit's `NSToolbarPrimaryTitleContainerView`. A SwiftUI app run in Urdu, right to left (`-AppleTextDirection YES`), draws گیا کام as لیا کام, by `cacheDisplay` and by the window server's own picture; left to right the bar has room there, and it is whole. Of every pair of Urdu letters begun with, a stroke passes the end by 4.7 pt at most; an en space before them is 7.3 pt wide, a no-break space 3.8.

## Rejected

The title drawn by the host itself, past its line: it would hide the cut an English app does make.

The process's language changed for each variant: a process reads it once, as it starts. Captures are since drawn by a process started in it ([ADR 0161](0161-a-capture-is-drawn-by-an-app-started-in-its-language.md)); `serve` still needs this.

## Limits

The attribute's name is in no header: a macOS that drops it cuts these titles in the capture again, and `truncated` says so.
